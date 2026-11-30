-- Wizard Meadow: builds the world when the server starts and runs everything in it.
local Modules = script.Parent:WaitForChild("Modules")
local Net = require(Modules.Net) -- creates the remotes first, so clients can find them
local Util = require(Modules.Util)
local World = require(Modules.World)
local Houses = require(Modules.Houses)
local NPC = require(Modules.NPC)
local Enemies = require(Modules.Enemies)
local Progress = require(Modules.Progress)
local Spells = require(Modules.Spells)
local Story = require(Modules.Story)

local C = Color3.fromRGB

Progress.start()
World.build()

-- Brookhollow: houses around the square, their doors facing the well
local village = Util.folder("Brookhollow", workspace)
local V = World.VILLAGE
for i = 1, 7 do
	local a = i / 7 * math.pi * 2 + 0.3
	local p = V + Vector3.new(math.cos(a) * 52, 0, math.sin(a) * 52)
	local cf = CFrame.lookAt(p, Vector3.new(V.X, 0, V.Z)) * CFrame.Angles(0, math.pi, 0)
	Houses.build(cf, village)
end
Houses.watch()
for _ = 1, 5 do
	NPC.villager(V, 30)
end

-- the well heals; the windmill turns faster if you push it
local wellPrompt = Util.prompt(World.wellPart, "Drink", "Well", 0, 12)
local wellCd = {}
wellPrompt.Triggered:Connect(function(player)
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
local millPrompt = Util.prompt(World.millHub, "Push the sails", "Windmill", 0, 40)
millPrompt.Triggered:Connect(function(player)
	World.mill.boost = math.min(6, World.mill.boost + 2.4)
	Net.notify(player, "The sails groan and pick up speed.", C(232, 220, 192))
end)

-- monsters: imps round the tower, slimes by the lake, wolves in the far woods, and the King in his hollow
local T = World.TOWER
for i = 1, 4 do
	local a = i / 4 * math.pi * 2 + 0.6
	Enemies.camp("imp", T + Vector3.new(math.cos(a) * 110, 0, math.sin(a) * 110), 3, 6)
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
	end
	if e.kind == "king" then
		Story.kingFallen(e.root.Position)
	end
end

Enemies.start()
Spells.start()
Story.start()
