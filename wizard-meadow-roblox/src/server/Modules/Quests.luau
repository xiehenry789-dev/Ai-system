-- Elders and their jobs. Talking to an elder opens a dialog: their greeting, the job on offer (or
-- the one you are on), and Accept or Hand in. Progress is kept in each player's Grimoire state.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(script.Parent.Net)
local Util = require(script.Parent.Util)
local Magic = require(script.Parent.Magic)
local Ach = require(script.Parent.Ach)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Content = require(ReplicatedStorage.Shared:WaitForChild("Content"))
local Book = require(ReplicatedStorage.Shared:WaitForChild("Spellbook"))

local Quests = {}
local C = Color3.fromRGB

local function qstate(player, id)
	local st = Magic.state[player]
	return st and st.quests[id]
end

-- the next job in a village's chain that is not finished
local function current(player, village)
	local chain = Config.Elders[village].chain
	for _, id in ipairs(chain) do
		local q = qstate(player, id)
		if not q or q.state ~= "done" then
			return id, q
		end
	end
	return nil
end

local function progressText(player, id)
	local q, def = qstate(player, id), Config.Quests[id]
	local g = def.goal
	if g.type == "kill" then
		return (q and q.n or 0) .. " / " .. g.n
	elseif g.type == "item" then
		local st = Magic.state[player]
		return math.min(st and st.inv[g.what] or 0, g.n) .. " / " .. g.n
	elseif g.type == "camp" then
		return (q and q.n or 0) >= 1 and "cleared" or "not yet"
	elseif g.type == "visit" then
		return (q and q.n or 0) >= 1 and "found" or "not yet"
	end
	return ""
end

local function complete(player, id)
	local q, def = qstate(player, id), Config.Quests[id]
	if not q or q.state ~= "active" then
		return false
	end
	local g = def.goal
	if g.type == "kill" then
		return (q.n or 0) >= g.n
	elseif g.type == "item" then
		local st = Magic.state[player]
		return (st.inv[g.what] or 0) >= g.n
	elseif g.type == "camp" or g.type == "visit" then
		return (q.n or 0) >= 1
	end
	return true
end

local function rewardText(def)
	local parts = {}
	if def.reward.xp then
		parts[#parts + 1] = def.reward.xp .. " XP"
	end
	if def.reward.gold then
		parts[#parts + 1] = def.reward.gold .. " gold"
	end
	for id, n in pairs(def.reward.items or {}) do
		parts[#parts + 1] = n .. " " .. (Book.Items[id] and Book.Items[id].name or id)
	end
	return table.concat(parts, ", ")
end

local Ground = require(ReplicatedStorage.Shared:WaitForChild("Ground"))
local W = require(ReplicatedStorage.Shared:WaitForChild("WorldData"))
local sites = {}
local function destination(def)
	local g = def.goal
	if g.pos then return g.pos, def.where end
	if g.what == "king" then return Config.Places.hollow + Vector3.new(0,0,-20), "Crown Hollow" end
	local foe = tonumber(string.match(g.what or "", "^foe(%d+)$"))
	if foe then
		for _, site in ipairs(sites) do
			if site.kind == "arena" and site.realm == foe then return site.pos, site.name end
		end
	end
	local best, score
	for _, camp in ipairs(W.camps) do
		local realm = Ground.realmAt(camp.pos.X, camp.pos.Z)
		if not g.realmKind or realm == g.realmKind then
			local matches = 0
			for i, creature in ipairs(camp.crew) do
				local kind = Config.kindOf(creature)
				if (g.type == "item" and Book.Drops[kind] and Book.Drops[kind][g.what])
					or (kind == g.what and (g.type == "kill" or (g.type == "camp" and i == 1))) then
					matches = matches + 1
				end
			end
			local weight = matches * 10 - (camp.level or 0) * 0.1
			if matches > 0 and (not best or weight > score) then best, score = camp, weight end
		end
	end
	if best then return best.pos, best.name end
	return nil, nil
end

-- everything the dialog window needs to draw
local function dialogFor(player, village)
	local elder = Config.Elders[village]
	local voice = Content.Voices[village] or elder.voice or {}
	local id, q = current(player, village)
	local d = { village = village, elder = elder.name, place = elder.title }
	if not id then
		d.text = voice.done or "That's everything I had for you. Thank you."
		return d
	end
	local def = Config.Quests[id]
	local root = Util.alive(player)
	if def.stand and root and (def.stand - root.Position).Magnitude > 30 then
		d.text = "Meet me at " .. def.atName .. " for the next job."
		d.pin, d.location = def.stand, elder.name
		return d
	end
	d.quest = { id = id, name = def.name, desc = def.desc, reward = rewardText(def), progress = progressText(player, id) }
	if not q then
		local offers = voice.offer or { "There's work, if you want it." }
		local done = 0
		for _, qid in ipairs(elder.chain) do
			local s = qstate(player, qid)
			if s and s.state == "done" then
				done = done + 1
			end
		end
		d.text = (done == 0 and (voice.hi or "") .. " " or "") .. offers[math.min(#offers, done + 1)]
		d.action = "accept"
	elseif complete(player, id) then
		d.text = "You've done it? Good. Here, as promised."
		d.action = "turnin"
	else
		d.text = voice.wait or "Still at it?"
		d.action = "wait"
		d.pin, d.location = destination(def)
	end
	return d
end

local talking = {}
function Quests.open(player, village)
	local root = Util.alive(player)
	talking[player] = { village = village, at = root and root.Position, t = os.clock() }
	Net.get("Dialog"):FireClient(player, dialogFor(player, village))
end

local function give(player, def)
	local Progress = require(script.Parent.Progress)
	if def.reward.xp then
		Progress.addXP(player, def.reward.xp)
	end
	if def.reward.gold then
		Progress.addGold(player, def.reward.gold)
	end
	for id, n in pairs(def.reward.items or {}) do
		Magic.give(player, id, n)
	end
end

local function act(player, action, village)
	local st = Magic.state[player]
	if not st or not Config.Elders[village] then
		return nil
	end
	local id = current(player, village)
	if not id then
		return dialogFor(player, village)
	end
	local def = Config.Quests[id]
	if action == "accept" and not st.quests[id] then
		st.quests[id] = { state = "active", n = 0, where = def.where }
		Net.notify(player, "New job: " .. def.name, C(235, 196, 110), "banner2")
		if def.goal.type == "talk" then
			st.quests[id].state = "done"
			give(player, def)
			Ach.bump(player, "quests")
		end
	elseif action == "turnin" and complete(player, id) then
		if def.goal.type == "item" then
			st.inv[def.goal.what] = st.inv[def.goal.what] - def.goal.n
		end
		st.quests[id].state = "done"
		Net.notify(player, "Job done: " .. def.name, C(235, 196, 110), "banner")
		if def.after then
			Net.notify(player, def.after, C(242, 230, 202), "banner2")
		end
		give(player, def)
		Ach.bump(player, "quests")
	end
	Magic.push(player)
	return dialogFor(player, village)
end

-- monsters and camps count toward the jobs you are on
function Quests.onKill(player, kind)
	local st = Magic.state[player]
	if not st then
		return
	end
	for id, q in pairs(st.quests) do
		local def = Config.Quests[id]
		if def and q.state == "active" and def.goal.type == "kill" and def.goal.what == kind and (q.n or 0) < def.goal.n then
			q.n = math.min(def.goal.n, (q.n or 0) + 1)
			if q.n == def.goal.n then
				Net.notify(player, def.name .. ": done. Go back to the elder.", C(235, 196, 110))
			end
			Magic.push(player)
		end
	end
end

function Quests.onCamp(player, kind)
	local st = Magic.state[player]
	if not st then
		return
	end
	for id, q in pairs(st.quests) do
		local def = Config.Quests[id]
		if def and q.state == "active" and def.goal.type == "camp" and def.goal.what == kind and (q.n or 0) < 1 then
			q.n = 1
			Net.notify(player, def.name .. ": done. Go back to the elder.", C(235, 196, 110))
			Magic.push(player)
		end
	end
end

-- ── the wanderers (Config.Wanderers): where they stand, and where their jobs send you ──
local spotsOf = {}

local function realmName(ri)
	local r = Ground.realms[ri]
	return r and r.name or "Meadowvale"
end

-- a place named in a job: { ruin = kind, realm = n } | { way = n } | { arrive = n }
local function resolve(Ruins, spec)
	if spec.ruin then
		for _, site in ipairs(Ruins.sites) do
			if site.kind == spec.ruin and site.realm == spec.realm then
				return site.pos, site.name .. " (" .. realmName(site.realm) .. ")", site.r, site.realm
			end
		end
		spec = { arrive = spec.realm }
	end
	if spec.way and W.ways[spec.way] then
		local w = W.ways[spec.way]
		return w.pos, w.name, 6, Ground.realmAt(w.pos.X, w.pos.Z) or 1
	end
	local r = Ground.realms[spec.arrive or 1]
	local p = r and r.arrive or W.places.start.pos
	return Ground.at(p), "where the portal sets you down in " .. realmName(spec.arrive or 1), 10, spec.arrive or 1
end

local function fill(text, def)
	return (string.gsub(text, "{(%w+)}", function(k)
		return def.fills[k] or ("{" .. k .. "}")
	end))
end

function Quests.wanderers(Ruins, NPC)
	sites = Ruins.sites
	local Enemies = Config.Enemies
	for key, w in pairs(Config.Wanderers) do
		spotsOf[key] = {}
		for i, id in ipairs(w.chain) do
			local def = Config.Quests[id]
			local atPos, atName, atR, atRealm = resolve(Ruins, def.at)
			def.atPos, def.atName = atPos, atName
			def.fills = { realm = realmName(atRealm) }
			local g = def.goal
			if g.site then
				local p, name, r, ri = resolve(Ruins, g.site)
				g.pos, g.r = p, r
				def.fills.site = name
				def.fills.realm = realmName(ri)
				def.where = name
			end
			if g.realmKind then
				-- the realm's own monsters: the first kind its camps have
				local kinds = {}
				for _, c in ipairs(W.camps) do
					if (Ground.realmAt(c.pos.X, c.pos.Z) or 1) == g.realmKind then
						for _, t in ipairs(c.crew) do
							local k = Config.kindOf(t)
							if Enemies[k] and k ~= "king" then
								table.insert(kinds, k)
							end
						end
					end
				end
				g.what = kinds[1] or "slime"
				def.fills.kind = Enemies[g.what] and Enemies[g.what].name or g.what
				def.fills.realm = realmName(g.realmKind)
				def.where = realmName(g.realmKind)
			end
			if g.what and string.sub(g.what, 1, 3) == "foe" then
				local ri = tonumber(string.sub(g.what, 4)) or 1
				def.fills.realm = realmName(ri)
				def.where = "the mist-walled arena in " .. realmName(ri)
			end
			def.where = def.where or atName
			-- the next job's place, for "find me at ..."
			local nextDef = Config.Quests[w.chain[i + 1] or ""]
			if nextDef then
				local _, nName = resolve(Ruins, nextDef.at)
				def.fills.next = nName
			end
			def.desc = fill(def.desc, def)
			if def.after then
				def.after = fill(def.after, def)
			end
			-- one of the wanderer at each place their story takes them
			local spotKey = math.floor(atPos.X) .. "," .. math.floor(atPos.Z)
			if not spotsOf[key][spotKey] then
				local out = Vector3.new(1, 0, 0.4).Unit * (atR + 12)
				local stand = Ground.at(atPos + out)
				spotsOf[key][spotKey] = { pos = stand, name = atName }
				local here = spotKey
				local p
				p = NPC.standing(stand, atPos, w.name, w.look, "Talk", function(player)
					local cur = current(player, key)
					local curDef = cur and Config.Quests[cur]
					local curKey = curDef and (math.floor(curDef.atPos.X) .. "," .. math.floor(curDef.atPos.Z))
					if (curKey == here) or (not cur and i == #w.chain) then
						Quests.open(player, key)
					elseif curDef then
						NPC.say(p, player, "Not here, not yet. Look for me at " .. curDef.atName .. ".")
					else
						NPC.say(p, player, w.voice.done)
					end
				end)
			end
			def.stand = spotsOf[key][spotKey].pos
		end
	end
end

-- reaching a place a job sends you to
local function visits()
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		local st = Magic.state[player]
		local root = Util.alive(player)
		if st and root then
			for id, q in pairs(st.quests) do
				local def = Config.Quests[id]
				local g = def and def.goal
				if q.state == "active" and g and g.type == "visit" and g.pos and (q.n or 0) < 1 then
					local d = (root.Position - g.pos) * Vector3.new(1, 0, 1)
					if d.Magnitude < (g.r or 10) + 18 and (not g.top or root.Position.Y > g.pos.Y + 25) then
						q.n = 1
						Net.notify(player, def.name .. ": found. Go back to " .. (def.atName or "them") .. ".", C(235, 196, 110), "banner2")
						Magic.push(player)
					end
				end
			end
		end
	end
end

function Quests.start()
	local elapsed = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed = elapsed + dt
		if elapsed >= 1 then
			elapsed = 0
			visits()
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		talking[p] = nil
	end)
	Net.get("QuestAction").OnServerInvoke = function(player, action, village, expected)
		-- only with the elder you are standing by
		local tk = talking[player]
		local root = Util.alive(player)
		if type(action) ~= "string" or not tk or tk.village ~= village or not root or not tk.at or (root.Position - tk.at).Magnitude > 30 or os.clock() - tk.t > 600 then
			Net.notify(player, "Talk to the elder first.", C(240, 180, 150))
			return nil
		end
		-- A second press on the last offer must never accept the next one.
		local id = current(player, village)
		local def = id and Config.Quests[id]
		if not def or id ~= expected or (def.stand and (root.Position - def.stand).Magnitude > 30) then
			return dialogFor(player, village)
		end
		return act(player, action, village)
	end
end

return Quests
