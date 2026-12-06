-- The browser game's scenery, everywhere it has it: trees, rocks, bushes, cacti, crystals, giant
-- mushrooms, camps, stalls, fences, lamp posts, the lairs of the guardians and the rest, baked
-- into large pieces (Shared/Looks/LandN) and built here by each player's game. Only the pieces
-- near you are built (nearest first), and pieces you have left far behind are taken down again,
-- so a slower computer only ever holds the realm you are in.
-- (The buildings' blocks and the things that stop you are made by the server: see Blocks.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Looks = require(script.Parent:WaitForChild("Looks"))

local LandView = { built = 0, total = 0, near = 1700, far = 2800 }
local player = Players.LocalPlayer

-- how far a piece is from a point: to the nearest edge of its box, along the ground
local function distTo(it, here)
	local dx = math.max(0, math.abs(here.X - it.center.X) - it.half.X)
	local dz = math.max(0, math.abs(here.Z - it.center.Z) - it.half.Z)
	return math.sqrt(dx * dx + dz * dz)
end

function LandView.start()
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = workspace
	local list = {}
	local data = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Looks")
	for _, m in ipairs(data:GetChildren()) do
		if string.sub(m.Name, 1, 4) == "Land" then
			for name, e in pairs(Looks.entries(m.Name)) do
				table.insert(list, { group = m.Name, name = name, center = e.min + e.size / 2, half = e.size / 2 })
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
		while true do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local here = root and root.Position or workspace.CurrentCamera.CFrame.Position
			local Perf = require(script.Parent:WaitForChild("Perf"))
			local near = Perf.low and LandView.near * 0.65 or LandView.near
			-- take down what is far behind
			for _, it in ipairs(list) do
				if it.part and distTo(it, here) > LandView.far then
					it.part:Destroy()
					it.part = nil
					LandView.built = LandView.built - 1
				end
			end
			-- build the nearest piece that is close enough and not built yet
			local best, bd = nil, near
			for _, it in ipairs(list) do
				if not it.part and not it.broken then
					local d = distTo(it, here)
					if d < bd then
						best, bd = it, d
					end
				end
			end
			if best and failed < 4 then
				local part = Looks.take(best.group, best.name)
				if part then
					failed = 0
					part.CFrame = CFrame.new(best.center)
					part.CastShadow = not Perf.low
					part.Parent = folder
					best.part = part
					LandView.built = LandView.built + 1
				else
					failed = failed + 1
					best.broken = true
				end
				task.wait()
			else
				task.wait(1)
			end
		end
	end)
end

return LandView
