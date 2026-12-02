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
	elseif g.type == "camp" then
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

-- everything the dialog window needs to draw
local function dialogFor(player, village)
	local elder = Config.Elders[village]
	local voice = Content.Voices[village] or {}
	local id, q = current(player, village)
	local d = { village = village, elder = elder.name }
	if not id then
		d.text = voice.done or "That's everything I had for you. Thank you."
		return d
	end
	local def = Config.Quests[id]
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
		st.quests[id] = { state = "active", n = 0 }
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
		if q.state == "active" and def.goal.type == "kill" and def.goal.what == kind then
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
		if q.state == "active" and def.goal.type == "camp" and def.goal.what == kind then
			q.n = 1
			Net.notify(player, def.name .. ": done. Go back to the elder.", C(235, 196, 110))
			Magic.push(player)
		end
	end
end

function Quests.start()
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		talking[p] = nil
	end)
	Net.get("QuestAction").OnServerInvoke = function(player, action, village)
		-- only with the elder you are standing by
		local tk = talking[player]
		local root = Util.alive(player)
		if type(action) ~= "string" or not tk or tk.village ~= village or not root or not tk.at or (root.Position - tk.at).Magnitude > 30 or os.clock() - tk.t > 600 then
			Net.notify(player, "Talk to the elder first.", C(240, 180, 150))
			return nil
		end
		return act(player, action, village)
	end
end

return Quests
