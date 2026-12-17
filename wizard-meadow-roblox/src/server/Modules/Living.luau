-- The living world: weather that comes and goes, signposts you can read (they set a waypoint),
-- lanterns you can light or put out, trees you can shake, flowers to pick and give away, and a
-- chest at every monster camp that opens once the camp is cleared.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local World = require(script.Parent.World)
local Scenery = require(script.Parent.Scenery)
local Magic = require(script.Parent.Magic)
local NPC = require(script.Parent.NPC)
local Ach = require(script.Parent.Ach)
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))

local Living = {}
local C = Color3.fromRGB
local M = Enum.Material

-- ── weather ──
-- clear most of the time; clouds, rain and now and then a storm. The sky changes here;
-- each player's game adds the rain and lightning (client/Modules/Weather).
local KINDS = {
	clear = { density = 0.32, haze = 1.4, cover = 0.55, cloud = C(255, 255, 255), bright = 2.2 },
	cloudy = { density = 0.38, haze = 2, cover = 0.72, cloud = C(220, 222, 228), bright = 1.8 },
	rain = { density = 0.45, haze = 2.6, cover = 0.85, cloud = C(170, 174, 184), bright = 1.4 },
	storm = { density = 0.52, haze = 3, cover = 0.92, cloud = C(110, 112, 124), bright = 1 },
}
local ORDER = { "clear", "clear", "cloudy", "rain", "clear", "cloudy", "storm", "rain" }
local function setWeather(kind)
	local k = KINDS[kind]
	ReplicatedStorage:SetAttribute("Weather", kind)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		TweenService:Create(atm, TweenInfo.new(20), { Density = k.density, Haze = k.haze }):Play()
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		TweenService:Create(clouds, TweenInfo.new(20), { Cover = k.cover, Color = k.cloud }):Play()
	end
	TweenService:Create(Lighting, TweenInfo.new(20), { Brightness = k.bright }):Play()
end

-- ── signposts: read them, and the way you choose is marked ──
local function signs()
	for _, s in ipairs(Scenery.signs) do
		Util.prompt(s.post, "Read", "Signpost", 0, 10).Triggered:Connect(function(player)
			local root = Util.alive(player)
			local lines, best, bd = {}, nil, nil
			for _, n in ipairs(s.names) do
				local d = (Vector3.new(n[2].X, 0, n[2].Z) - s.pos).Magnitude
				lines[#lines + 1] = n[1] .. " · " .. math.floor(d / 10 + 0.5) * 10 .. " studs"
				-- the arm you are facing becomes your waypoint
				if root then
					local face = root.CFrame.LookVector * Vector3.new(1, 0, 1)
					local way = (n[2] - s.pos) * Vector3.new(1, 0, 1)
					local dot = (face.Magnitude > 0.01 and way.Magnitude > 0.01) and face.Unit:Dot(way.Unit) or -1
					if not bd or dot > bd then
						best, bd = n, dot
					end
				end
			end
			Net.notify(player, table.concat(lines, "   |   "), C(242, 230, 202))
			if best then
				Net.get("Waypoint"):FireClient(player, best[2], best[1])
			end
		end)
	end
end

-- ── lanterns: light one by day, or put one out by night ──
local function lanterns()
	for _, l in ipairs(World.lanterns) do
		local prompt = Util.prompt(l.glass, "Light", "Lantern", 0, 9)
		l.light:GetPropertyChangedSignal("Enabled"):Connect(function()
			prompt.ActionText = l.light.Enabled and "Put out" or "Light"
		end)
		prompt.Triggered:Connect(function()
			l.light.Enabled = not l.light.Enabled
			l.glass.Material = l.light.Enabled and M.Neon or M.Glass
		end)
	end
end

-- ── trees: shake one for leaves, and now and then an apple ──
local function trees()
	for _, t in ipairs(World.trees) do
		local shaken = 0
		Util.prompt(t.trunk, "Shake", "Tree", 0, 10).Triggered:Connect(function(player)
			local leaves = Util.part({ Size = Vector3.one, Position = t.pos + Vector3.new(0, 10 * t.scale, 0), Transparency = 1, CanCollide = false, CanQuery = false })
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(C(110, 170, 70), C(160, 200, 90))
			pe.Size = NumberSequence.new(0.4)
			pe.Speed = NumberRange.new(2, 6)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Lifetime = NumberRange.new(1.5, 2.5)
			pe.Acceleration = Vector3.new(0, -6, 0)
			pe.Rate = 0
			pe.Parent = leaves
			pe:Emit(30)
			Debris:AddItem(leaves, 3)
			if os.clock() > shaken and math.random() < 0.35 then
				shaken = os.clock() + 60
				local _, hum = Util.alive(player)
				if hum then
					hum.Health = math.min(hum.MaxHealth, hum.Health + 15)
				end
				Net.notify(player, "An apple drops. Crisp.", C(200, 240, 160))
			end
		end)
	end
end

-- ── flowers: pick a patch (it grows back), give them to villagers ──
local GIFT = { "For me? Nobody's brought me flowers since before the wards went quiet.", "These smell like spring. Here, it isn't much, but take it.", "Oh! I'll put these on the sill. Thank you, wizard." }
local function flowers()
	for _, patch in ipairs(Scenery.flowerPatches) do
		local spot = Util.part({ Size = Vector3.new(1, 1, 1), Position = patch.center + Vector3.new(0, 1, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = workspace.Scenery })
		local prompt = Util.prompt(spot, "Pick flowers", "", 0, 9)
		prompt.Triggered:Connect(function(player)
			prompt.Enabled = false
			for _, p in ipairs(patch.parts) do
				p.Transparency = 1
			end
			Magic.give(player, "flower", 1, true)
			local st = Magic.state[player]
			Net.notify(player, "Flowers (" .. (st and st.inv.flower or 0) .. "). Someone in a village might like these.", C(255, 200, 224))
			task.delay(120, function()
				for _, p in ipairs(patch.parts) do
					p.Transparency = 0
				end
				prompt.Enabled = true
			end)
		end)
	end
	NPC.gift = function(player)
		local st = Magic.state[player]
		if not st or (st.inv.flower or 0) <= 0 then
			return nil
		end
		st.inv.flower = st.inv.flower - 1
		local Progress = require(script.Parent.Progress)
		Progress.addGold(player, math.random(3, 8))
		Ach.bump(player, "flowers")
		Magic.push(player)
		return Util.pick(GIFT)
	end
end

-- ── treasure chests hidden all over the world, where the browser game has them ──
-- each can be opened once by each player every twenty minutes
function Living.addWorldChest(pos, yaw, element)
	local f = workspace:FindFirstChild("Treasure") or Util.folder("Treasure", workspace)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local box = Util.part({ Name = "Chest", Size = Vector3.new(3, 2.2, 2.2), CFrame = cf * CFrame.new(0, 1.1, 0), Material = M.WoodPlanks, Color = C(120, 76, 40), Parent = f })
	Util.mark("World", "Chest", cf, f, { standIns = { box } })
	local glint = Instance.new("Sparkles")
	glint.SparkleColor = C(255, 220, 130)
	glint.Parent = box
	local prompt = Util.prompt(box, "Open", "Treasure chest", 0.4, 9)
	local opened = setmetatable({}, {__mode="k"})
	prompt.Triggered:Connect(function(player)
		local root=Util.alive(player)
		if not root or (root.Position-box.Position).Magnitude>13 then return end
		if opened[player] and os.clock() - opened[player] < 20 * 60 then
			Net.notify(player, "Empty. Someone will have hidden something new in it by tomorrow.", C(232, 220, 192))
			return
		end
		opened[player] = os.clock()
		local Progress = require(script.Parent.Progress)
		local Levels = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Levels"))
		local Ground = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Ground"))
		local ri = Ground.realmAt(pos.X, pos.Z) or 1
		local Atlas = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Atlas"))
		local lv = (ri == 1 and Atlas.levelAt(pos.X, pos.Z)) or Levels.inBand(ri, 0.5)
		local g1, g2 = Levels.goldFor(lv)
		Progress.addGold(player, math.random(g1, g2) * 6)
		Progress.addXP(player, Levels.xpFor(lv) * 2)
		Magic.give(player, "dust", math.random(2, 5) + math.floor(lv / 100))
		local list = Book.Reagents[element]
		if not list then
			list = {}
			for _, l in pairs(Book.Reagents) do
				for _, id in ipairs(l) do
					table.insert(list, id)
				end
			end
		end
		Magic.give(player, list[math.random(1, #list)], math.random(2, 3) + math.floor(lv / 150))
		if math.random() < 0.5 then
			Magic.give(player, "r" .. ((element and table.find(Book.SchoolOrder, element)) and element or Book.SchoolOrder[math.random(1, #Book.SchoolOrder)]), 1)
		end
		Net.get("FX"):FireAllClients("burst", box.Position + Vector3.new(0, 1.5, 0), 4, C(255, 214, 120), "light")
		Ach.bump(player, "chests")
	end)
end

-- ── camp chests: locked while the camp stands, open once it is cleared ──
local chests = {}
function Living.addChest(camp)
	local cf = CFrame.new(camp.center + Vector3.new(7, 0, 7)) * CFrame.Angles(0, math.random() * 6.28, 0)
	local box = Util.part({ Name = "Chest", Size = Vector3.new(3, 2.2, 2.2), CFrame = cf * CFrame.new(0, 1.1, 0), Material = M.WoodPlanks, Color = C(120, 76, 40), Parent = workspace.Enemies })
	Util.mark("World", "Chest", cf, workspace.Enemies, { standIns = { box } })
	local prompt = Util.prompt(box, "Open", "Chest", 0.5, 9)
	prompt.Enabled = false
	local chest = { camp = camp, prompt = prompt, opened = {} }
	chests[#chests + 1] = chest
	prompt.Triggered:Connect(function(player)
		if not prompt.Enabled or not camp.cleared then return end
		if chest.opened[player] then
			Net.notify(player, "Empty. It fills again when the camp does.", C(232, 220, 192))
			return
		end
		chest.opened[player] = true
		local Progress = require(script.Parent.Progress)
		local L = require(ReplicatedStorage.Shared.Levels)
		local low, high = L.goldFor(camp.level)
		Progress.addGold(player, math.random(low, high) * 6)
		Progress.addXP(player, L.xpFor(camp.level) * 3)
		Magic.give(player, "dust", math.random(2, 4))
		local reag = {}
		for _, list in pairs(Book.Reagents) do
			for _, id in ipairs(list) do
				reag[#reag + 1] = id
			end
		end
		Magic.give(player, reag[math.random(1, #reag)], 2)
		if math.random() < 0.35 then
			Magic.give(player, "r" .. Book.SchoolOrder[math.random(1, #Book.SchoolOrder)], 1)
		end
		Ach.bump(player, "chests")
	end)
	return chest
end

function Living.start()
	signs()
	lanterns()
	trees()
	flowers()
	setWeather("clear")
	task.spawn(function()
		local k = 1
		while true do
			task.wait(180 + math.random() * 180)
			k = k % #ORDER + 1
			setWeather(ORDER[k])
		end
	end)
	-- chests unlock when their camp is empty, and lock (and refill) when it fills again
	task.spawn(function()
		while true do
			task.wait(2)
			for _, c in ipairs(chests) do
				local alive = 0
				for _, e in ipairs(c.camp.alive) do
					if not e.dead then
						alive = alive + 1
					end
				end
				local open = alive == 0 and c.camp.cleared == true
				if open ~= c.prompt.Enabled then
					c.prompt.Enabled = open
					if not open then
						c.opened = {}
					end
				end
			end
		end
	end)
end

return Living
