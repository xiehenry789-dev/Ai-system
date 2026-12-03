-- The browser game's scenery, everywhere it has it: trees, rocks, bushes, cacti, crystals, giant
-- mushrooms, camps, stalls, fences, lamp posts, the lairs of the guardians and the rest, baked
-- into large pieces (Shared/Looks/LandN) and built here by each player's game, nearest first.
-- (The buildings' blocks and the things that stop you are made by the server: see Blocks.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Looks = require(script.Parent:WaitForChild("Looks"))

local LandView = { built = 0, total = 0 }
local player = Players.LocalPlayer

function LandView.start()
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = workspace
	local list = {}
	local data = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Looks")
	for _, m in ipairs(data:GetChildren()) do
		if string.sub(m.Name, 1, 4) == "Land" then
			for name, e in pairs(Looks.entries(m.Name)) do
				table.insert(list, { group = m.Name, name = name, center = e.min + e.size / 2 })
			end
		end
	end
	LandView.total = #list
	task.spawn(function()
		-- the monsters first: they matter more than scenery if mesh memory runs short
		for name in pairs(Looks.entries("Monsters")) do
			Looks.warm("Monsters", name)
			task.wait()
		end
		local failed = 0
		while #list > 0 and failed < 4 do
			-- the piece nearest the player next
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local here = root and root.Position or workspace.CurrentCamera.CFrame.Position
			local best, bd = 1, math.huge
			for i, it in ipairs(list) do
				local d = (Vector3.new(it.center.X, 0, it.center.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude
				if d < bd then
					best, bd = i, d
				end
			end
			local it = table.remove(list, best)
			local part = Looks.take(it.group, it.name)
			failed = part and 0 or failed + 1
			if part then
				part.CFrame = CFrame.new(it.center)
				part.CastShadow = true
				part.Parent = folder
			end
			LandView.built = LandView.built + 1
			task.wait()
		end
	end)
end

return LandView
