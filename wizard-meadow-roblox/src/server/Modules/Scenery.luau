-- The small things in the meadow that do something: the ruins and standing stones by the tower,
-- flowers to pick and signposts to read. (Farms, rocks, bushes, stalls and the rest come from the
-- browser game's own world: see Blocks and the client's Land.)
local Util = require(script.Parent.Util)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Places = require(Shared:WaitForChild("Config")).Places
local Ground = require(Shared:WaitForChild("Ground"))

local Scenery = { flowerPatches = {}, signs = {} }
local C = Color3.fromRGB
local M = Enum.Material
local rand = Random.new(7)

local function r(a, b)
	return a + rand:NextNumber() * (b - a)
end

-- crumbling stone walls with gaps, near the tower
local function ruins(f)
	local o = Places.ruins
	local rf = Util.folder("RuinParts", f)
	local _, rid = Util.mark("World", "Ruins", CFrame.new(o), f, {})
	f = rf
	task.defer(function()
		Util.standIn(rf, rid)
	end)
	local walls = { { Vector3.new(0, 0, 0), 0, 26 }, { Vector3.new(13, 0, 12), math.pi / 2, 22 }, { Vector3.new(-13, 0, 10), math.pi / 2, 16 } }
	for _, w in ipairs(walls) do
		local base = CFrame.new(o + w[1]) * CFrame.Angles(0, w[2], 0)
		for x = -w[3] / 2, w[3] / 2 - 2, 2.2 do
			local h = math.floor(r(1, 6))
			for y = 0, h - 1 do
				if rand:NextNumber() > 0.12 then
					Util.part({ Size = Vector3.new(2.1, 1.6, 2), CFrame = base * CFrame.new(x + (y % 2) * 1.1, y * 1.6 + 0.8, 0) * CFrame.Angles(0, r(-0.05, 0.05), 0),
						Material = M.Cobblestone, Color = C(118 + y * 4, 116 + y * 4, 110 + y * 4), Parent = f })
				end
			end
		end
	end
	for _ = 1, 12 do
		Util.part({ Size = Vector3.new(r(1, 2), r(0.8, 1.4), r(1, 2)), CFrame = CFrame.new(o + Vector3.new(r(-16, 16), 0.5, r(-6, 18))) * CFrame.Angles(r(0, 1), r(0, 6), r(0, 1)),
			Material = M.Cobblestone, Color = C(112, 110, 104), Parent = f })
	end
end

-- a ring of standing stones, the first thing you see when you wake
local function stones(f)
	local o = Places.stones
	local sf = Util.folder("StoneParts", f)
	local _, sid = Util.mark("World", "StandingStones", CFrame.new(o), f, {})
	f = sf
	task.defer(function()
		Util.standIn(sf, sid)
	end)
	for k = 1, 9 do
		local a = k / 9 * math.pi * 2
		local h = r(8, 13)
		Util.part({ Size = Vector3.new(3, h, 2), CFrame = CFrame.new(o + Vector3.new(math.cos(a) * 16, h / 2 - 0.5, math.sin(a) * 16)) * CFrame.Angles(r(-0.08, 0.08), -a, r(-0.08, 0.08)),
			Material = M.Slate, Color = C(126, 124, 132), Parent = f })
		if k % 3 == 0 then
			local b = (k + 1) / 9 * math.pi * 2
			local m = (Vector3.new(math.cos(a), 0, math.sin(a)) + Vector3.new(math.cos(b), 0, math.sin(b))) * 8
			Util.part({ Size = Vector3.new(12, 2, 2.4), CFrame = CFrame.new(o + m + Vector3.new(0, h + 0.5, 0)) * CFrame.Angles(0, -(a + b) / 2 + math.pi / 2, 0),
				Material = M.Slate, Color = C(116, 114, 122), Parent = f })
		end
	end
end


-- a farm behind the cottage: a fenced field of crop rows and a haystack

local FLOWER = { C(250, 120, 170), C(120, 160, 255), C(255, 255, 240), C(255, 210, 90), C(190, 120, 240) }
local function flowers(f)
	local avoid = { Places.tower, Places.village, Places.hollow, Places.lake }
	for _ = 1, 70 do
		local a, d = rand:NextNumber() * math.pi * 2, r(40, 640)
		local center = Ground.at(Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
		local ok = true
		for _, q in ipairs(avoid) do
			if (center - Vector3.new(q.X, 0, q.Z)).Magnitude < 40 then
				ok = false
			end
		end
		if ok then
			local col = FLOWER[rand:NextInteger(1, #FLOWER)]
			local patch = { center = center, parts = {} }
			for _ = 1, rand:NextInteger(6, 12) do
				local p = Ground.at(center + Vector3.new(r(-5, 5), 0, r(-5, 5)))
				patch.parts[#patch.parts + 1] = Util.part({ Size = Vector3.new(0.15, 1, 0.15), Position = p + Vector3.new(0, 0.5, 0), Material = M.Grass, Color = C(80, 140, 60), CanCollide = false, CastShadow = false, Parent = f })
				patch.parts[#patch.parts + 1] = Util.ball(p + Vector3.new(0, 1.1, 0), 0.32, { Material = M.SmoothPlastic, Color = col, CanCollide = false, CastShadow = false, Parent = f })
			end
			Scenery.flowerPatches[#Scenery.flowerPatches + 1] = patch
		end
	end
end


-- signposts where the paths leave the tower
local function signpost(pos, names, f)
	pos = Ground.at(pos)
	local post = Util.part({ Size = Vector3.new(0.7, 10, 0.7), Position = pos + Vector3.new(0, 5, 0), Material = M.Wood, Color = C(70, 46, 28), Parent = f })
	Scenery.signs[#Scenery.signs + 1] = { post = post, pos = pos, names = names }
	for i, n in ipairs(names) do
		local dir = (Vector3.new(n[2].X, 0, n[2].Z) - pos).Unit
		local arm = Util.part({ Size = Vector3.new(6, 1.4, 0.3), CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(3, 9.2 - i * 1.7, 0),
			Material = M.WoodPlanks, Color = C(150, 112, 72), Parent = f })
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local g = Instance.new("SurfaceGui")
			g.Face = face
			g.CanvasSize = Vector2.new(300, 70)
			g.Parent = arm
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.Text = n[1]
			t.Font = Enum.Font.Fantasy
			t.TextScaled = true
			t.TextColor3 = C(40, 24, 12)
			t.Parent = g
		end
	end
end

-- market stall, crates and barrels in the village

function Scenery.build()
	local f = Util.folder("Scenery", workspace)
	ruins(f)
	stones(f)
	flowers(f)
	signpost(Places.tower + Vector3.new(16, 0, 30), { { "Brookhollow", Places.village }, { "Eastmere", Places.eastmere }, { "Crown Hollow", Places.hollow }, { "The Lake", Places.lake } }, f)
	signpost(Places.village + Vector3.new(-40, 0, -14), { { "Old Tower", Places.tower }, { "Eastmere", Places.eastmere }, { "Crown Hollow", Places.hollow } }, f)
	signpost(Places.eastmere + Vector3.new(-36, 0, -30), { { "Brookhollow", Places.village }, { "Old Tower", Places.tower } }, f)
	signpost(Places.lake + Vector3.new(80, 0, 40), { { "Old Tower", Places.tower }, { "Brookhollow", Places.village } }, f)
end

return Scenery
