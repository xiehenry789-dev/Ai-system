-- Wizard Meadow: builds the world when the server starts and runs everything in it.
-- Each part starts on its own: if one fails, the rest still load and Output names the part that broke.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Modules = script.Parent:WaitForChild("Modules")
local C = Color3.fromRGB

-- the loading screen reads these to show what is being built
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STEPS, done = 25, 0
ReplicatedStorage:SetAttribute("WorldReady", false)
local function step(name, fn)
	ReplicatedStorage:SetAttribute("LoadStage", name)
	task.wait()
	local ok, err = pcall(fn)
	done = done + 1
	ReplicatedStorage:SetAttribute("LoadProgress", done / STEPS)
	if not ok then
		warn("[Wizard Meadow] " .. name .. " failed: " .. tostring(err))
	end
	return ok
end

local Net, Util, World, Houses, NPC, Enemies, Progress, Spells, Story, Scenery, Magic, Village, Living, Lore, Rift, Quests, Land, Config, WD
step("Loading modules", function()
	Net = require(Modules.Net)
	Magic = require(Modules.Magic)
	Util = require(Modules.Util)
	World = require(Modules.World)
	Progress = require(Modules.Progress)
	Enemies = require(Modules.Enemies)
	NPC = require(Modules.NPC)
	Houses = require(Modules.Houses)
	Spells = require(Modules.Spells)
	Story = require(Modules.Story)
	Scenery = require(Modules.Scenery)
	Village = require(Modules.Village)
	Living = require(Modules.Living)
	Lore = require(Modules.Lore)
	Rift = require(Modules.Rift)
	Quests = require(Modules.Quests)
	Land = require(Modules.Land)
	Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	WD = Config.World
end)

-- a monster camp with a chest beside it
local function camp(kind, center, n, r, opts)
	local c = Enemies.camp(kind, center, n, r, opts)
	if kind ~= "king" and Living then
		Living.addChest(c)
	end
	return c
end

-- you play in first person, like the original
StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
local function firstPerson(p)
	p.CameraMode = Enum.CameraMode.LockFirstPerson
end
Players.PlayerAdded:Connect(firstPerson)
for _, p in ipairs(Players:GetPlayers()) do
	firstPerson(p)
end

step("Progress", function()
	Progress.start()
end)
step("World", function()
	World.build()
end)
step("The land round the tower", function()
	-- the meadow first, so there is ground under everyone straight away; the rest fills in below
	Land.buildNear(World.TOWER, 600)
end)
step("Buildings", function()
	World.buildBlocks()
end)
step("Scenery", function()
	Scenery.build()
end)

step("Houses", function()
	-- your own cottage by the tower, then Brookhollow's houses round the square, doors facing the well
	local cot = WD.places.cot
	Houses.build(CFrame.new(cot.pos) * CFrame.Angles(0, cot.yaw or 0, 0), Util.folder("Cottage", workspace), { noResident = true })
	-- every village of the browser game's, with its own houses where they stand there
	for _, v in ipairs(WD.villages) do
		local ok, err = pcall(Village.build, v.name, v.pos, { radius = v.r * 1.9 })
		if not ok then
			warn("[Wizard Meadow] village " .. v.name .. " failed: " .. tostring(err))
		end
	end
	-- the farmhouses and homesteads between the villages
	for _, h in ipairs(WD.houses) do
		if not h.used then
			h.used = true
			pcall(Houses.build, CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0), Util.folder("Homesteads", workspace), {})
		end
	end
	Houses.watch()
end)

step("Well and windmill", function()
	local wellCd = {}
	Util.prompt(World.wellPart, "Drink", "Well", 0, 12).Triggered:Connect(function(player)
		if wellCd[player] and os.clock() < wellCd[player] then
			Net.notify(player, "The bucket is still coming up.", C(191, 227, 255))
			return
		end
		wellCd[player] = os.clock() + 15
		local _, hum = Util.alive(player)
		if hum then
			hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * 0.3)
		end
		Net.notify(player, "Cold, and it tastes of stone. You feel better.", C(191, 227, 255))
	end)
	Util.prompt(World.millHub, "Push the sails", "Windmill", 0, 40).Triggered:Connect(function(player)
		World.mill.boost = math.min(6, World.mill.boost + 2.4)
		Net.notify(player, "The sails groan and pick up speed.", C(232, 220, 192))
	end)
end)

step("Monsters", function()
	-- every camp of the browser game's, where it has them, with the same crews; each realm's camps
	-- spread over its band of levels, the browser game's gentlest camps lowest
	local Levels = require(ReplicatedStorage.Shared:WaitForChild("Levels"))
	local Ground = require(ReplicatedStorage.Shared:WaitForChild("Ground"))
	local lo, hi = {}, {}
	for _, c in ipairs(WD.camps) do
		local ri = Ground.realmAt(c.pos.X, c.pos.Z) or 1
		lo[ri] = math.min(lo[ri] or math.huge, c.lv)
		hi[ri] = math.max(hi[ri] or -math.huge, c.lv)
	end
	for _, c in ipairs(WD.camps) do
		local ri = Ground.realmAt(c.pos.X, c.pos.Z) or 1
		local t = (hi[ri] > lo[ri]) and (c.lv - lo[ri]) / (hi[ri] - lo[ri]) or 0.5
		local level = Levels.inBand(ri, 0.05 + t * 0.8)
		local crew = {}
		for _, t in ipairs(c.crew) do
			table.insert(crew, Config.kindOf(t))
		end
		local ok, err = pcall(camp, crew[1], c.pos, #crew, math.min(c.r * 0.6, 18), { crew = crew, name = c.name, level = level })
		if not ok then
			warn("[Wizard Meadow] camp " .. c.name .. " failed: " .. tostring(err))
		end
	end
	-- small bands roaming the meadow
	for _, r in ipairs(WD.roamers) do
		local crew = {}
		for _, t in ipairs(r.crew) do
			table.insert(crew, Config.kindOf(t))
		end
		local d = (Vector3.new(r.pos.X, 0, r.pos.Z) - Vector3.new(World.TOWER.X, 0, World.TOWER.Z)).Magnitude
		pcall(camp, crew[1], r.pos, #crew, 8, { crew = crew, name = "Roaming band", level = Levels.inBand(1, math.clamp(d / 700, 0, 1) * 0.5) })
	end
	-- the Hollow King on his throne in Crown Hollow
	camp("king", World.HOLLOW + Vector3.new(0, 0, -20), 1, 0, { level = Levels.inBand(1, 0.9) })
	-- a Warden at each ward stone
	-- the land guardians, each in its lair (the first three are the Wardens of the ward stones)
	for _, g in ipairs(Config.Guardians) do
		-- the strongest thing in its realm
		g.level = Levels.inBand(Ground.realmAt(g.pos.X, g.pos.Z) or 1, 1)
		Enemies.guardianLair(g, g.pos)
	end
	-- far camps can wake before the land under them is built: build it first
	Enemies.ensureGround = function(pos)
		if not Land.done then
			Land.buildNear(pos, 160)
		end
	end
	Enemies.onGuardianDefeated = function(def, pos)
		if def.foe then
			require(Modules.Ruins).felled(def)
			return
		end
		Story.wardenFreed(def, pos)
	end
	Enemies.onKilled = function(e, player)
		if player and player.Parent then
			-- what a kill is worth follows the monster's level (bosses many times over)
			local L = require(ReplicatedStorage.Shared:WaitForChild("Levels"))
			local boss = e.guardian and 15 or (e.cfg.boss and 10 or 1)
			local g1, g2 = L.goldFor(e.level or 1)
			Progress.addXP(player, L.xpFor(e.level or 1) * boss)
			Progress.addGold(player, math.random(g1, g2) * boss)
			Magic.drop(player, e.kind, e.guardian ~= nil)
		end
		if e.kind == "king" then
			Story.kingFallen(e.root.Position)
		end
		Story.onKill(player, e.kind)
	end
	Enemies.onCampCleared = function(camp, player)
		if player and player.Parent and camp.kind ~= "king" then
			Magic.campCleared(player, camp)
			Story.onCamp(player, camp.kind)
		end
	end
	Enemies.start()
end)

step("Grimoire", function()
	Magic.start()
end)
step("Reagents", function()
	Magic.plantReagents()
end)
step("Spells", function()
	Spells.start()
end)
step("Merchants", function()
	Village.start()
end)
step("Jobs", function()
	Quests.start()
end)
step("Living world", function()
	Living.start()
end)
step("Treasure", function()
	for _, c in ipairs(WD.chests) do
		Living.addWorldChest(c.pos, c.yaw, c.el)
	end
end)
step("Lore", function()
	Lore.build()
end)
step("Rift", function()
	Rift.build()
end)
step("Portals", function()
	local Portals = require(Modules.Portals)
	Portals.build()
	Portals.start()
end)
step("Waystones", function()
	local Waystones = require(Modules.Waystones)
	Waystones.build()
	Waystones.start()
end)
step("Resting places", function()
	require(Modules.Rest).start()
end)
step("Ruins and great foes", function()
	local Ruins = require(Modules.Ruins)
	local L = require(ReplicatedStorage.Shared:WaitForChild("Levels"))
	Ruins.build()
	-- what an old chest holds: gold for its level, a potion now and then, a reagent or a rune
	Ruins.onLoot = function(player, level, pos)
		local g1, g2 = L.goldFor(level)
		local gold = math.random(g1, g2) * 6
		Progress.addGold(player, gold)
		Net.notify(player, "+" .. gold .. " gold", C(255, 210, 120))
		Progress.addXP(player, L.xpFor(level) * 2)
		if math.random() < 0.45 then
			Magic.give(player, math.random() < 0.3 and "bigpotion" or "potion", 1)
		end
		Magic.drop(player, "ruin", false)
		if math.random() < 0.25 then
			Magic.campCleared(player, nil, "Among the old things: a rune of %s.")
		end
	end
	-- a great foe felled: a fortune, flasks, and the first time, one more flask for good
	Ruins.onFoeFelled = function(player, def, first)
		local g1, g2 = L.goldFor(def.level)
		Progress.addGold(player, math.random(g1, g2) * 40)
		Progress.addXP(player, L.xpFor(def.level) * 25)
		Magic.give(player, "bigpotion", 3)
		Magic.give(player, "dust", 12)
		Magic.campCleared(player, nil, "It leaves a rune of %s behind.")
		if first then
			require(Modules.Rest).refill(player)
			Net.notify(player, "Your flasks grow: " .. (player:GetAttribute("FlaskMax") or 3) .. " now.", C(255, 200, 120), "banner2")
			require(Modules.Ach).bump(player, "foe")
		end
	end
	Ruins.start()
	-- the wanderers stand by the ruins their stories pass through
	Quests.wanderers(Ruins, NPC)
end)
step("Story", function()
	Story.start()
end)
ReplicatedStorage:SetAttribute("WorldReady", true)
print("[Wizard Meadow] ready")
-- the rest of the land, out to the mountains at the edge of the world, fills in while you play
task.spawn(function()
	local ok, err = pcall(Land.build, function(f)
		ReplicatedStorage:SetAttribute("LandProgress", f)
	end)
	if not ok then
		warn("[Wizard Meadow] land failed: " .. tostring(err))
	end
	print("[Wizard Meadow] the whole land is built")
end)
