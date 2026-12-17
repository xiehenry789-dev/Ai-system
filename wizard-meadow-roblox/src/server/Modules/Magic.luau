-- Each player's Grimoire: which spells they know and at what rank, the five they have equipped,
-- what is in their bag, their skill points, and the spell they are studying.
-- Also grows the glowing reagents you pick up, and decides what monsters drop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))
local Places = require(ReplicatedStorage.Shared:WaitForChild("Config")).Places

local Magic = { state = {} }
local C = Color3.fromRGB

local function fresh()
	local rank = {}
	for i = 1, #Book.Spells do
		rank[i] = 0
	end
	rank[1] = 1 -- everyone starts knowing Fireball
	return { rank = rank, equip = { 1, 0, 0, 0, 0 }, inv = { dust = 4, potion = 1 }, points = 0, study = nil,
		quests = {}, lore = {}, ach = {}, stats = { kills = 0, chests = 0, camps = 0, guard = 0, quests = 0, flowers = 0, rift = 0, king = 0, story = 0 } }
end

function Magic.load(player, saved)
	local st = fresh()
	if type(saved) == "table" then
		local function dict(t)
			return type(t) == "table" and t or {}
		end
		for key, r in pairs(dict(saved.rank)) do
			local i = tonumber(key)
			if i and Book.Spells[i] and type(r) == "number" and r == r then
				st.rank[i] = math.clamp(math.floor(r), 0, 10)
			end
		end
		st.rank[1] = math.max(1, st.rank[1])
		local equipped, seen = false, {}
		for k = 1, 5 do
			local i = tonumber(dict(saved.equip)[k] or dict(saved.equip)[tostring(k)])
			st.equip[k] = i and not seen[i] and (st.rank[i] or 0) > 0 and i or 0
			if st.equip[k] > 0 then seen[i] = true end
			equipped = equipped or st.equip[k] > 0
		end
		if not equipped then
			st.equip[1] = 1
		end
		if type(saved.inv) == "table" then
			st.inv = {}
			for id, n in pairs(saved.inv) do
				if type(id) == "string" and type(n) == "number" and n >= 1 and n < math.huge then
					st.inv[id] = math.min(1000000000, math.floor(n))
				end
			end
		end
		local points = tonumber(saved.points)
		st.points = points and points == points and math.clamp(math.floor(points), 0, 1000) or 0
		local study = saved.study
		if type(study) == "table" and Book.Spells[study.i] and st.rank[study.i] < 10
			and type(study.t) == "number" and study.t == study.t and type(study.dur) == "number" and study.dur > 0 and study.dur < math.huge then
			st.study = { i = study.i, t = math.clamp(study.t, 0, study.dur), dur = study.dur }
		end
		for id, q in pairs(dict(saved.quests)) do
			if type(id) == "string" and type(q) == "table" and (q.state == "done" or q.state == "active") then
				local n = tonumber(q.n)
				st.quests[id] = { state = q.state, n = n and n == n and math.clamp(math.floor(n), 0, 100000) or 0,
					where = type(q.where) == "string" and q.where or nil }
			end
		end
		for _, id in ipairs(dict(saved.lore)) do
			if type(id) == "string" and not table.find(st.lore, id) then table.insert(st.lore, id) end
		end
		local awarded = {}
		for _, id in ipairs(dict(saved.ach)) do
			if type(id) == "string" and not awarded[id] then
				table.insert(st.ach, id)
				awarded[id] = true
			end
		end
		for key, v in pairs(dict(saved.stats)) do
			if type(key) == "string" and type(v) == "number" and v == v and v >= 0 and v < math.huge then
				st.stats[key] = math.floor(v)
			end
		end
	end
	Magic.state[player] = st
	Magic.push(player)
end

function Magic.save(player)
	return Magic.state[player]
end

function Magic.reset(player)
	Magic.state[player] = fresh()
	Magic.push(player)
end

-- send the whole book to that player's screen
function Magic.push(player)
	local st = Magic.state[player]
	if st then
		Net.get("BookState"):FireClient(player, st)
	end
end

function Magic.give(player, id, n, quiet)
	local st = Magic.state[player]
	if not st or n <= 0 then
		return
	end
	st.inv[id] = (st.inv[id] or 0) + n
	if not quiet then
		local item = Book.Items[id]
		Net.notify(player, "+" .. n .. " " .. (item and item.name or id), item and item.color or C(232, 220, 192))
	end
	Magic.push(player)
end

function Magic.addPoint(player)
	local st = Magic.state[player]
	if st then
		st.points = st.points + 1
		Magic.push(player)
	end
end

local function costOf(st, i)
	local s = Book.Spells[i]
	return st.rank[i] > 0 and s.rankCost or s.recipe
end

local function missing(st, cost)
	local out = {}
	for id, n in pairs(cost) do
		if (st.inv[id] or 0) < n then
			out[#out + 1] = (n - (st.inv[id] or 0)) .. " " .. (Book.Items[id] and Book.Items[id].name or id)
		end
	end
	return out
end

-- Study a new spell, or rank one up (which also needs a skill point)
local function study(player, i)
	local st, s = Magic.state[player], Book.Spells[i]
	if not st or not s then
		return false, "No such spell."
	end
	if st.study then
		return false, "Already studying " .. Book.Spells[st.study.i].name .. "."
	end
	local r = st.rank[i]
	local Levels = require(ReplicatedStorage.Shared:WaitForChild("Levels"))
	if r >= Levels.MAX_RANK then
		return false, "Already mastered."
	end
	-- each spell has a level to learn it at, and each rank after the first asks a little more
	local need = Levels.rankLevel(i, r)
	if (player:GetAttribute("Level") or 1) < need then
		return false, (r == 0 and "You can learn " or "You can rank up ") .. s.name .. " at level " .. need .. "."
	end
	if r > 0 and st.points <= 0 then
		return false, "Ranking up needs a skill point. You earn one each level."
	end
	local cost = costOf(st, i)
	local m = missing(st, cost)
	if #m > 0 then
		return false, "Still need " .. table.concat(m, ", ") .. "."
	end
	for id, n in pairs(cost) do
		st.inv[id] = st.inv[id] - n
	end
	if r > 0 then
		st.points = st.points - 1
	end
	-- ranking up is quicker than learning from scratch
	local dur = r > 0 and math.max(8, s.study * 0.35) or s.study
	st.study = { i = i, t = 0, dur = dur }
	Magic.push(player)
	return true, (r > 0 and "Studying rank " .. (r + 1) .. " of " or "Studying ") .. s.name .. "."
end

local function assignSlot(bar, i, slot)
	local previous = table.find(bar, i)
	if slot == nil then
		if previous then
			for k = 1, 5 do
				if k ~= previous and bar[k] > 0 then
					bar[previous] = 0
					return true, "Unequipped."
				end
			end
			return false, "Keep one spell on your bar."
		end
		slot = table.find(bar, 0)
		if not slot then return false, "Choose the slot to replace." end
	end
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 5 then
		return false, "There are only five slots."
	end
	if previous then bar[previous] = bar[slot] end
	bar[slot] = i
	return true, Book.Spells[i].name .. " is in slot " .. slot .. "."
end

-- ── reagents: little glowing plants you walk over to pick ──
local nodes = {}
local function plant(id, pos, folder)
	local item = Book.Items[id]
	local color = item and item.color or C(200, 255, 200)
	local stem = Util.part({ Size = Vector3.new(0.3, 2.2, 0.3), Position = pos + Vector3.new(0, 1.1, 0), Material = Enum.Material.Grass, Color = C(70, 130, 60), CanCollide = false, Parent = folder })
	local head = Util.ball(pos + Vector3.new(0, 2.5, 0), 0.6, { Material = Enum.Material.Neon, Color = color, CanCollide = false, Parent = stem })
	-- one leaf, not three: there are hundreds of these (fewer parts for slower machines)
	Util.part({ Size = Vector3.new(1.4, 0.1, 0.6), CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.random() * 6, 0.4) * CFrame.new(0.5, 0, 0),
		Material = Enum.Material.Grass, Color = C(80, 150, 66), CanCollide = false, CanQuery = false, CastShadow = false, Parent = stem })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = head
	nodes[#nodes + 1] = { id = id, pos = pos, stem = stem, head = head, light = light, up = true }
	if #nodes % 6 ~= 0 then
		-- hundreds of lights are too many: only some of them glow on the ground round them
		light.Enabled = false
	end
	nodes[#nodes].glows = light.Enabled
end

local function scatter(id, center, r0, r1, count, folder)
	for _ = 1, count do
		local a, d = math.random() * math.pi * 2, r0 + math.random() * (r1 - r0)
		plant(id, Vector3.new(center.X + math.cos(a) * d, 0, center.Z + math.sin(a) * d), folder)
	end
end

function Magic.plantReagents()
	local f = Util.folder("Reagents", workspace)
	-- the browser game's own reagent spots, all over the world, where they grow there
	local W = require(ReplicatedStorage.Shared:WaitForChild("WorldData"))
	local planted = 0
	for _, n in ipairs(W.nodes) do
		if Book.Items[n.id] then
			plant(n.id, n.pos, f)
			planted = planted + 1
		end
	end
	if planted == 0 then
		Magic.scatterReagents(f)
	end
	Magic.startPicking()
end

-- the old hand-placed reagents, only if the world has none of its own
function Magic.scatterReagents(f)
	local T, L, H = Places.tower, Places.lake, Places.hollow
	scatter("sunleaf", T, 40, 220, 16, f)
	scatter("feather", T, 150, 360, 10, f)
	scatter("sunstone", T + Vector3.new(0, 0, 200), 0, 120, 7, f)
	for _, w in ipairs(Places.wards) do
		scatter("moonpetal", w, 10, 30, 3, f)
		scatter("stormglass", w, 18, 34, 2, f)
		scatter("prism", w, 8, 20, 1, f)
	end
	scatter("frostbloom", L, 64, 74, 6, f)
	scatter("icecrystal", L, 62, 72, 6, f)
	scatter("sandrose", L, 62, 70, 5, f)
	scatter("fireopal", H, 30, 90, 5, f)
	scatter("sulfur", H, 40, 110, 6, f)
	scatter("gravedust", H, 20, 80, 6, f)
	for _, id in ipairs({ "glowcap", "vineheart", "orchid" }) do
		scatter(id, Vector3.zero, 320, 470, 8, f)
	end
	scatter("ironore", Vector3.zero, 470, 530, 7, f)
end

-- picking: walk close; they grow back after a while
function Magic.startPicking()
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in ipairs(Players:GetPlayers()) do
				local root = Util.alive(player)
				if root then
					for _, n in ipairs(nodes) do
						local dx, dz = root.Position.X - n.pos.X, root.Position.Z - n.pos.Z
						if n.up and dx * dx + dz * dz < 25 and math.abs(root.Position.Y - n.pos.Y) < 12 then
							n.up = false
							n.stem.Transparency = 1
							n.head.Transparency = 1
							n.light.Enabled = false
							for _, c in ipairs(n.stem:GetChildren()) do
								if c:IsA("BasePart") then
									c.Transparency = 1
								end
							end
							Magic.give(player, n.id, math.random(1, 2))
							task.delay(90, function()
								n.up = true
								n.stem.Transparency = 0
								n.head.Transparency = 0
								n.light.Enabled = n.glows
								for _, c in ipairs(n.stem:GetChildren()) do
									if c:IsA("BasePart") then
										c.Transparency = 0
									end
								end
							end)
						end
					end
				end
			end
		end
	end)
end

-- ── what monsters leave behind ──
local DROPS = Book.Drops -- shared with the Grimoire's field notes
function Magic.drop(player, kind, boss)
	if not DROPS[kind] and not boss and kind ~= "king" then
		-- a creature of the realms: a little dust and now and then a reagent
		if math.random() < 0.6 then
			Magic.give(player, "dust", math.random(1, 2))
		end
		if math.random() < 0.4 then
			local all = {}
			for _, list in pairs(Book.Reagents) do
				for _, id in ipairs(list) do
					table.insert(all, id)
				end
			end
			Magic.give(player, all[math.random(1, #all)], 1)
		end
		return
	end
	for id, chance in pairs(DROPS[kind] or {}) do
		if math.random() < chance then
			Magic.give(player, id, kind == "king" and 3 or 1)
		end
	end
	if math.random() < 0.6 then
		Magic.give(player, "dust", math.random(1, 2))
	end
	if kind == "king" or boss then
		-- the King and the Wardens leave runes and a heart behind
		if kind ~= "king" then
			Magic.give(player, "heart", 1)
		end
		for _ = 1, 3 do
			Magic.give(player, "r" .. Book.SchoolOrder[math.random(1, #Book.SchoolOrder)], 1)
		end
		Magic.give(player, "dust", 8)
	end
end

-- clearing a camp shakes loose a rune
function Magic.campCleared(player, _, text)
	local school = Book.SchoolOrder[math.random(1, #Book.SchoolOrder)]
	Magic.give(player, "r" .. school, 1)
	Magic.give(player, "dust", 3)
	Net.notify(player, (text or "The camp is cleared. A rune of %s lies in the ashes."):format(Book.Schools[school].name), Book.Schools[school].color, "banner2")
end

function Magic.start()
	local fn = Net.get("BookAction")
	local lastAsk = {}
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		lastAsk[p] = nil
	end)
	fn.OnServerInvoke = function(player, action, i, slot)
		-- a few asks a second at most, and only spell numbers that exist
		local now = os.clock()
		if lastAsk[player] and now - lastAsk[player] < 0.15 then
			return false, "One thing at a time."
		end
		lastAsk[player] = now
		if action == "get" then
			return Magic.state[player]
		end
		if not player:GetAttribute("Playing") then
			return false, "Start playing first."
		end
		if type(i) ~= "number" or i ~= math.floor(i) or not Book.Spells[i] then
			return false, "Choose a spell from the book."
		end
		if action == "equip" then
			local st = Magic.state[player]
			if not st or st.rank[i] <= 0 then return false, "Learn it first." end
			local changed, message = assignSlot(st.equip, i, slot)
			if changed then Magic.push(player) end
			return changed, message
		end
		if action == "study" then
			return study(player, i)
		end
		return false, "Unknown book action."
	end
	-- studying goes on while you play
	RunService.Heartbeat:Connect(function(dt)
		for player, st in pairs(Magic.state) do
			local s = st.study
			if s and player.Parent and player:GetAttribute("Playing") then
				s.t = s.t + dt
				if s.t >= s.dur then
					st.study = nil
					st.rank[s.i] = st.rank[s.i] + 1
					local sp = Book.Spells[s.i]
					if st.rank[s.i] == 1 then
						Net.notify(player, "Learned " .. sp.name, sp.color, "banner")
						local placed = false
						for k = 1, 5 do
							if st.equip[k] == 0 and not placed then
								st.equip[k] = s.i
								placed = true
							end
						end
					else
						Net.notify(player, sp.name .. " is now rank " .. st.rank[s.i], sp.color, "banner")
					end
					Magic.push(player)
					require(script.Parent.Ach).check(player)
				end
			end
		end
	end)
end

return Magic
