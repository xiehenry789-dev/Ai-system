-- Wizard Meadow: builds the world when the server starts and runs everything in it.
-- Each part starts on its own: if one fails, the rest still load and Output names the part that broke.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Modules = script.Parent:WaitForChild("Modules")
local C = Color3.fromRGB

-- the loading screen reads these to show what is being built
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STEPS, done = 13, 0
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

local Net, Util, World, Houses, NPC, Enemies, Progress, Spells, Story, Scenery, Magic, Village, Living, Lore, Rift, Quests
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
end)

-- a monster camp with a chest beside it
local function camp(kind, center, n, r)
	local c = Enemies.camp(kind, center, n, r)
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
step("Scenery", function()
	Scenery.build()
end)

step("Houses", function()
	-- your own cottage by the tower, then Brookhollow's houses round the square, doors facing the well
	Houses.build(CFrame.lookAt(World.COTTAGE, World.TOWER) * CFrame.Angles(0, math.pi, 0), Util.folder("Cottage", workspace), { noResident = true })
	Village.build("Brookhollow", World.VILLAGE, { houses = 7 })
	Village.build("Eastmere", World.EASTMERE, { houses = 6, radius = 46, villagers = 4, lanterns = true })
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
	-- the meadow round the tower
	local meadow = { "slime", "archer", "spider", "wisp" }
	for i, p in ipairs(World.CAMPS) do
		camp(meadow[(i - 1) % #meadow + 1], p, 3, 6)
	end
	-- the lake shore
	local L = World.LAKE
	camp("bog", L + Vector3.new(80, 0, -20), 2, 8)
	camp("crab", L + Vector3.new(-10, 0, -85), 3, 8)
	camp("mirebeetle", L + Vector3.new(-90, 0, 10), 3, 8)
	camp("slime", L + Vector3.new(30, 0, 85), 3, 6)
	-- the woods at the edge of the meadow
	camp("wolf", Vector3.new(-320, 0, -200), 4, 10)
	camp("brute", Vector3.new(330, 0, -260), 2, 9)
	camp("stalker", Vector3.new(-400, 0, 150), 2, 8)
	camp("oakheart", Vector3.new(30, 0, 440), 1, 0)
	camp("shroomling", Vector3.new(-440, 0, -40), 3, 8)
	camp("junglespider", Vector3.new(190, 0, -400), 2, 8)
	camp("wolf", Vector3.new(440, 0, 120), 3, 9)
	-- round Crown Hollow, and the King himself
	local H = World.HOLLOW
	camp("skeleton", H + Vector3.new(125, 0, 0), 3, 7)
	camp("ghost", H + Vector3.new(-125, 0, 0), 2, 7)
	camp("golem", H + Vector3.new(0, 0, 135), 1, 0)
	camp("gravebat", H + Vector3.new(80, 0, -110), 3, 6)
	camp("king", H + Vector3.new(0, 0, -20), 1, 0)
	-- a Warden at each ward stone
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	for _, g in ipairs(Config.Guardians) do
		Enemies.guardianLair(g, World.WARDS[g.ward] + Vector3.new(0, 0, 34))
	end
	Enemies.onGuardianDefeated = function(def, pos)
		Story.wardenFreed(def, pos)
	end
	Enemies.onKilled = function(e, player)
		if player and player.Parent then
			Progress.addXP(player, e.cfg.xp)
			Progress.addGold(player, math.random(e.cfg.gold[1], e.cfg.gold[2]))
			Magic.drop(player, e.kind)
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

step("Spells", function()
	Magic.start()
	Magic.plantReagents()
	Spells.start()
	Village.start()
	Quests.start()
end)
step("Living world", function()
	Living.start()
end)
step("Lore", function()
	Lore.build()
end)
step("Rift", function()
	Rift.build()
end)
step("Story", function()
	Story.start()
end)
ReplicatedStorage:SetAttribute("WorldReady", true)
print("[Wizard Meadow] ready")
