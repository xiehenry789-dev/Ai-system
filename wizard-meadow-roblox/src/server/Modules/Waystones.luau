-- The waystones of the browser game: one by every village, the crossing in the meadow, Crown
-- Hollow and the great landmarks out in the biomes. Touch one to attune to it; then, from the
-- world map (M), travel to any stone you have attuned. Attuned stones are kept in the
-- player's "Ways" attribute (one bit per stone), which Progress saves with everything else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local W = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldData"))

local Waystones = { parts = {} }
local C = Color3.fromRGB
local M = Enum.Material

local function has(mask, i)
	return math.floor((mask or 0) / 2 ^ (i - 1)) % 2 == 1
end
Waystones.has = has

local function attune(player, i)
	local mask = player:GetAttribute("Ways") or 0
	if has(mask, i) then
		return false
	end
	player:SetAttribute("Ways", mask + 2 ^ (i - 1))
	return true
end

function Waystones.build()
	local f = Util.folder("Waystones", workspace)
	local Ground = require(ReplicatedStorage.Shared:WaitForChild("Ground"))
	for _, w in ipairs(W.ways) do
		w.pos = Ground.at(w.pos)
	end
	for i, w in ipairs(W.ways) do
		local base = Util.part({ Name = "Waystone", Size = Vector3.new(6, 1.4, 6), CFrame = CFrame.new(w.pos + Vector3.new(0, 0.4, 0)), Material = M.Slate, Color = C(96, 96, 108), Parent = f })
		local stone = Util.part({ Size = Vector3.new(2.6, 9, 2.6), CFrame = CFrame.new(w.pos + Vector3.new(0, 5.2, 0)) * CFrame.Angles(0, math.rad(45), 0), Material = M.Slate, Color = C(120, 124, 140), Parent = f })
		local rune = Util.part({ Size = Vector3.new(2.8, 2.8, 2.8), CFrame = CFrame.new(w.pos + Vector3.new(0, 10.8, 0)) * CFrame.Angles(math.rad(45), math.rad(45), 0), Material = M.Neon, Color = C(106, 180, 255),
			Transparency = 0.25, CanCollide = false, Parent = f })
		local light = Instance.new("PointLight")
		light.Color = C(106, 180, 255)
		light.Range = 16
		light.Brightness = 1.2
		light.Parent = rune
		Waystones.parts[i] = { stone = stone, rune = rune }
		local prompt = Util.prompt(stone, "Attune", w.name ~= "" and w.name or "Waystone", 0.6, 12)
		prompt.Triggered:Connect(function(player)
			if attune(player, i) then
				Net.notify(player, "Waystone: " .. w.name, C(106, 180, 255), "banner")
				Net.notify(player, "Attuned. Open the map (M) to travel to any stone you have touched.", C(232, 240, 255), "banner2")
			else
				Net.notify(player, "You are already attuned to " .. w.name .. ". Open the map (M) to travel.", C(200, 220, 255))
			end
		end)
	end
end

function Waystones.start()
	local cooldown = {}
	Net.get("Travel").OnServerEvent:Connect(function(player, i)
		if type(i) ~= "number" or not W.ways[i] then
			return
		end
		local root = Util.alive(player)
		if not root then
			return
		end
		if not has(player:GetAttribute("Ways"), i) then
			Net.notify(player, "You have not touched that waystone yet.", C(240, 160, 130))
			return
		end
		if cooldown[player] and os.clock() < cooldown[player] then
			return
		end
		cooldown[player] = os.clock() + 4
		Net.get("Fade"):FireClient(player, 1.2)
		task.wait(0.6)
		local Land = require(script.Parent.Land)
		if not Land.done then
			Land.buildNear(W.ways[i].pos, 200)
		end
		root = Util.alive(player)
		if root then
			local w = W.ways[i]
			Util.streamTo(player, w.pos)
			root.CFrame = CFrame.new(w.pos + Vector3.new(6, 4, 6))
			root.AssemblyLinearVelocity = Vector3.zero
			Net.notify(player, w.name, C(106, 180, 255), "banner")
		end
	end)
	game:GetService("Players").PlayerAdded:Connect(function(player)
		-- the meadow crossing is known from the start
		for i, w in ipairs(W.ways) do
			if w.found then
				attune(player, i)
			end
		end
	end)
end

return Waystones
