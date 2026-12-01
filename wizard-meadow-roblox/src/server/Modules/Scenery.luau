-- The small things that make the meadow feel lived in: ruins and standing stones by the tower,
-- a farm with fences and crops, flowers, rocks, bushes, signposts, haystacks, crates and a market stall.
local Util = require(script.Parent.Util)
local Places = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Places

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

local function fence(a, b, f)
	local d = b - a
	local n = math.max(1, math.floor(d.Magnitude / 6))
	for k = 0, n do
		Util.part({ Size = Vector3.new(0.6, 4, 0.6), Position = a + d * (k / n) + Vector3.new(0, 2, 0), Material = M.Wood, Color = C(110, 78, 48), Parent = f })
	end
	for _, y in ipairs({ 1.6, 3.2 }) do
		Util.part({ Size = Vector3.new(0.3, 0.5, d.Magnitude), CFrame = CFrame.lookAt(a + d / 2 + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), Material = M.WoodPlanks, Color = C(130, 92, 58), Parent = f })
	end
end

-- a farm behind the cottage: a fenced field of crop rows and a haystack
local function farm(f)
	local o = Places.cottage + Vector3.new(-40, 0, 10)
	local w, d = 34, 26
	local c = { o + Vector3.new(-w / 2, 0, -d / 2), o + Vector3.new(w / 2, 0, -d / 2), o + Vector3.new(w / 2, 0, d / 2), o + Vector3.new(-w / 2, 0, d / 2) }
	for i = 1, 4 do
		if i ~= 3 then
			fence(c[i], c[i % 4 + 1], f)
		end
	end
	for row = -d / 2 + 3, d / 2 - 3, 3 do
		Util.part({ Size = Vector3.new(w - 4, 0.6, 1.4), Position = o + Vector3.new(0, 0.3, row), Material = M.Ground, Color = C(96, 70, 46), Parent = f })
		for x = -w / 2 + 3, w / 2 - 3, 2 do
			Util.part({ Size = Vector3.new(0.9, r(1, 1.8), 0.9), Position = o + Vector3.new(x, 1.2, row), Material = M.Grass, Color = C(110, 170, 70), CanCollide = false, Parent = f })
		end
	end
	for k = 1, 2 do
		Util.cylinder(o + Vector3.new(w / 2 + 6, 0, -6 + k * 7), 3.6, 2.4, { Material = M.Grass, Color = C(214, 184, 96), Parent = f })
	end
end

local FLOWER = { C(250, 120, 170), C(120, 160, 255), C(255, 255, 240), C(255, 210, 90), C(190, 120, 240) }
local function flowers(f)
	local avoid = { Places.tower, Places.village, Places.hollow, Places.lake }
	for _ = 1, 70 do
		local a, d = rand:NextNumber() * math.pi * 2, r(30, 420)
		local center = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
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
				local p = center + Vector3.new(r(-5, 5), 0, r(-5, 5))
				patch.parts[#patch.parts + 1] = Util.part({ Size = Vector3.new(0.15, 1, 0.15), Position = p + Vector3.new(0, 0.5, 0), Material = M.Grass, Color = C(80, 140, 60), CanCollide = false, CastShadow = false, Parent = f })
				patch.parts[#patch.parts + 1] = Util.ball(p + Vector3.new(0, 1.1, 0), 0.32, { Material = M.SmoothPlastic, Color = col, CanCollide = false, CastShadow = false, Parent = f })
			end
			Scenery.flowerPatches[#Scenery.flowerPatches + 1] = patch
		end
	end
end

local function rocksAndBushes(f)
	for _ = 1, 60 do
		local a, d = rand:NextNumber() * math.pi * 2, r(40, 520)
		local p = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		if rand:NextNumber() < 0.5 then
			local s = r(1.5, 4)
			Util.part({ Size = Vector3.new(s * r(1, 1.6), s, s * r(1, 1.4)), CFrame = CFrame.new(p + Vector3.new(0, s * 0.3, 0)) * CFrame.Angles(r(0, 0.4), r(0, 6), r(0, 0.4)),
				Material = M.Slate, Color = C(120, 118, 114), Parent = f })
		else
			for k = 1, 3 do
				Util.ball(p + Vector3.new(r(-1.5, 1.5), 1.2 + k * 0.2, r(-1.5, 1.5)), r(1.4, 2.2), { Material = M.Grass, Color = C(70 + k * 10, 130 + k * 10, 56), CanCollide = false, Parent = f })
			end
		end
	end
end

-- signposts where the paths leave the tower
local function signpost(pos, names, f)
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
local function village(f)
	local V = Places.village
	local s = CFrame.new(V + Vector3.new(-18, 0, 14)) * CFrame.Angles(0, 0.4, 0)
	for _, x in ipairs({ -4, 4 }) do
		for _, z in ipairs({ -2.5, 2.5 }) do
			Util.part({ Size = Vector3.new(0.5, 7, 0.5), CFrame = s * CFrame.new(x, 3.5, z), Material = M.Wood, Color = C(100, 70, 44), Parent = f })
		end
	end
	Util.part({ Size = Vector3.new(9, 0.6, 5.6), CFrame = s * CFrame.new(0, 3, 0), Material = M.WoodPlanks, Color = C(150, 110, 70), Parent = f })
	for k = 0, 4 do
		Util.part({ Size = Vector3.new(1.8, 0.3, 6.4), CFrame = s * CFrame.new(-3.6 + k * 1.8, 7.2, 0) * CFrame.Angles(0.12, 0, 0), Material = M.Fabric, Color = k % 2 == 0 and C(190, 60, 50) or C(240, 230, 210), Parent = f })
	end
	for k = 1, 6 do
		Util.ball((s * CFrame.new(-3 + k, 3.6, r(-1, 1))).Position, 0.45, { Material = M.SmoothPlastic, Color = k % 2 == 0 and C(220, 60, 40) or C(240, 170, 40), Parent = f })
	end
	for k = 1, 8 do
		local a = rand:NextNumber() * math.pi * 2
		local p = V + Vector3.new(math.cos(a) * r(30, 40), 0, math.sin(a) * r(30, 40))
		if rand:NextNumber() < 0.5 then
			Util.part({ Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(p + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, r(0, 6), 0), Material = M.WoodPlanks, Color = C(150, 110, 66), Parent = f })
		else
			Util.cylinder(p, 3, 1.2, { Material = M.WoodPlanks, Color = C(120, 80, 46), Parent = f })
		end
	end
end

function Scenery.build()
	local f = Util.folder("Scenery", workspace)
	ruins(f)
	stones(f)
	farm(f)
	flowers(f)
	rocksAndBushes(f)
	village(f)
	signpost(Places.tower + Vector3.new(16, 0, 30), { { "Brookhollow", Places.village }, { "Eastmere", Places.eastmere }, { "Crown Hollow", Places.hollow }, { "The Lake", Places.lake } }, f)
	signpost(Places.village + Vector3.new(-40, 0, -14), { { "Old Tower", Places.tower }, { "Eastmere", Places.eastmere }, { "Crown Hollow", Places.hollow } }, f)
	signpost(Places.eastmere + Vector3.new(-36, 0, -30), { { "Brookhollow", Places.village }, { "Old Tower", Places.tower } }, f)
	signpost(Places.lake + Vector3.new(80, 0, 40), { { "Old Tower", Places.tower }, { "Brookhollow", Places.village } }, f)
end

return Scenery
