-- Wizard Meadow: builds the world when the server starts and runs everything in it.
-- Each part starts on its own: if one fails, the rest still load and Output names the part that broke.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Modules = script.Parent:WaitForChild("Modules")
local C = Color3.fromRGB

-- the loading screen reads these to show what is being built
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STEPS, done = 10, 0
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

local Net, Util, World, Houses, NPC, Enemies, Progress, Spells, Story, Scenery, Magic
step("Loading modules", function()
	Net = require(Modules.Net)
	-- the models imported from the browser game, wherever they were left in Studio
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Assets")).collect()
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
end)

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
	local village = Util.folder("Brookhollow", workspace)
	local V = World.VILLAGE
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + 0.3
		local p = V + Vector3.new(math.cos(a) * 52, 0, math.sin(a) * 52)
		Houses.build(CFrame.lookAt(p, Vector3.new(V.X, 0, V.Z)) * CFrame.Angles(0, math.pi, 0), village)
	end
	Houses.watch()
end)

step("Villagers", function()
	for _ = 1, 5 do
		NPC.villager(World.VILLAGE, 30)
	end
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
	for _, p in ipairs(World.IMP_CAMPS) do
		Enemies.camp("imp", p, 3, 6)
	end
	Enemies.camp("slime", World.LAKE + Vector3.new(80, 0, -20), 3, 8)
	Enemies.camp("slime", World.LAKE + Vector3.new(-10, 0, -85), 3, 8)
	Enemies.camp("wolf", Vector3.new(-320, 0, -200), 4, 10)
	Enemies.camp("wolf", Vector3.new(330, 0, -260), 4, 10)
	Enemies.camp("king", World.HOLLOW + Vector3.new(0, 0, -20), 1, 0)
	for _, w in ipairs(World.WARDS) do
		Enemies.camp("imp", w + Vector3.new(24, 0, 0), 2, 5)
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
	end
	Enemies.onCampCleared = function(kind, player)
		if player and player.Parent and kind ~= "king" then
			Magic.campCleared(player)
		end
	end
	Enemies.start()
end)

step("Spells", function()
	Magic.start()
	Magic.plantReagents()
	Spells.start()
end)
step("Story", function()
	Story.start()
end)
ReplicatedStorage:SetAttribute("WorldReady", true)
print("[Wizard Meadow] ready")
