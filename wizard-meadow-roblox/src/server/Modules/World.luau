-- Builds Meadowvale: the meadow, the lake, the Old Tower, the ward stones, the woods,
-- Brookhollow village, the windmill and well, and Crown Hollow to the south.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Util = require(script.Parent.Util)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Models = require(Shared:WaitForChild("Models"))
local Places = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Places

local World = {}
World.TOWER = Places.tower
World.VILLAGE = Places.village
World.HOLLOW = Places.hollow
World.LAKE = Places.lake
World.WARDS = Places.wards
World.COTTAGE = Places.cottage
World.RUINS = Places.ruins
World.STONES = Places.stones
World.IMP_CAMPS = Places.impCamps
World.wardParts = {}
World.lanterns = {}

local C = Color3.fromRGB
local M = Enum.Material

local function terrain()
	local T = workspace.Terrain
	T:Clear()
	T:FillBlock(CFrame.new(0, -8, 0), Vector3.new(1700, 16, 1700), M.Grass)
	-- a ring of rolling hills closes the meadow in
	for i = 1, 46 do
		local a = i / 46 * math.pi * 2 + math.random() * 0.1
		local r = 560 + math.random() * 160
		T:FillBall(Vector3.new(math.cos(a) * r, -30 + math.random() * 20, math.sin(a) * r), 60 + math.random() * 50, M.Grass)
	end
	-- a few gentle swells inside
	local keep = { World.TOWER, World.VILLAGE, World.HOLLOW, World.LAKE, World.WARDS[1], World.WARDS[2], World.WARDS[3] }
	for i = 1, 12 do
		local a, r = math.random() * math.pi * 2, 140 + math.random() * 300
		local p = Vector3.new(math.cos(a) * r, -34, math.sin(a) * r)
		local clear = true
		for _, q in ipairs(keep) do
			if (Vector3.new(q.X, -34, q.Z) - p).Magnitude < 130 then
				clear = false
			end
		end
		if clear then
			T:FillBall(p, 40, M.Grass)
		end
	end
	-- the lake: sand shore, a bowl, water
	local L = World.LAKE
	T:FillCylinder(CFrame.new(L.X, -2, L.Z), 4, 70, M.Sand)
	T:FillCylinder(CFrame.new(L.X, -7, L.Z), 14, 62, M.Air)
	T:FillCylinder(CFrame.new(L.X, -16, L.Z), 6, 64, M.Mud)
	T:FillCylinder(CFrame.new(L.X, -8, L.Z), 12, 62, M.Water)
	-- Crown Hollow: dead ground where nothing grows
	local H = World.HOLLOW
	T:FillCylinder(CFrame.new(H.X, -4, H.Z), 8, 95, M.Ground)
	T:FillCylinder(CFrame.new(H.X, -3, H.Z), 6, 70, M.Slate)
	-- paths between the places that matter
	local function path(a, b)
		local d = (b - a)
		local n = math.ceil(d.Magnitude / 10)
		for k = 0, n do
			local p = a + d * (k / n)
			T:FillBlock(CFrame.new(p.X, -2, p.Z) * CFrame.Angles(0, math.atan2(d.X, d.Z), 0), Vector3.new(9, 4, 14), M.Ground)
		end
	end
	path(World.TOWER + Vector3.new(0, 0, 20), World.VILLAGE)
	path(World.TOWER, World.HOLLOW + Vector3.new(0, 0, 90))
	for _, w in ipairs(World.WARDS) do
		path(World.TOWER, w)
	end
end

local function tower()
	local f = Util.folder("OldTower", workspace)
	local base = World.TOWER
	local mesh = Assets.get("World", "OldTower")
	if mesh then
		Assets.place(mesh, CFrame.new(base), f)
	end
	if not mesh then
	Util.cylinder(base - Vector3.new(0, 1, 0), 3, 17, { Material = M.Cobblestone, Color = C(120, 116, 110), Parent = f })
	Util.cylinder(base, 64, 13, { Material = M.Cobblestone, Color = C(150, 146, 138), Parent = f })
	-- the roof: stacked rings that narrow to a point
	for i = 0, 15 do
		Util.cylinder(base + Vector3.new(0, 64 + i * 1.6, 0), 1.7, 15.5 - i * 0.95, { Material = M.Slate, Color = C(52, 62, 96), Parent = f })
	end
	Util.ball(base + Vector3.new(0, 91, 0), 0.9, { Material = M.Metal, Color = C(217, 164, 65), Parent = f })
	Util.cylinder(base + Vector3.new(0, 63, 0), 1.2, 14.2, { Material = M.Cobblestone, Color = C(110, 106, 100), Parent = f })
	Util.part({ Size = Vector3.new(5, 9, 1), Position = base + Vector3.new(0, 4.5, 13), Color = C(80, 52, 30), Material = M.WoodPlanks, Parent = f })
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + 0.4
		Util.part({ Size = Vector3.new(2, 4, 0.5), CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 13.1, 22 + i * 9, math.sin(a) * 13.1)) * CFrame.Angles(0, -a + math.pi / 2, 0),
			Color = C(25, 22, 30), Parent = f })
	end
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = base + Vector3.new(0, 0.5, 24)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = f
end

local function wards()
	local f = Util.folder("Wards", workspace)
	for i, w in ipairs(World.WARDS) do
		for k = 1, 6 do
			local a = k / 6 * math.pi * 2
			local h = 9 + math.random() * 5
			Util.part({ Size = Vector3.new(3, h, 2), CFrame = CFrame.new(w + Vector3.new(math.cos(a) * 14, h / 2 - 0.5, math.sin(a) * 14)) * CFrame.Angles(math.random() * 0.1, -a, math.random() * 0.1),
				Material = M.Slate, Color = C(110, 110, 118), Parent = f })
		end
		local stone = Util.part({ Name = "WardStone" .. i, Size = Vector3.new(4, 10, 4), Position = w + Vector3.new(0, 5, 0), Material = M.Slate, Color = C(90, 90, 100), Parent = f })
		local rune = Util.part({ Name = "Rune", Size = Vector3.new(1.2, 6, 4.2), Position = w + Vector3.new(0, 5.5, 0), Material = M.Neon, Color = C(255, 214, 140), Transparency = 0.85, CanCollide = false, Parent = stone })
		local light = Instance.new("PointLight")
		light.Color = C(255, 214, 140)
		light.Range = 30
		light.Brightness = 0
		light.Parent = rune
		World.wardParts[i] = { stone = stone, rune = rune, light = light }
	end
end

function World.lightWard(i)
	local w = World.wardParts[i]
	if not w or w.lit then
		return
	end
	w.lit = true
	w.rune.Transparency = 0
	w.light.Brightness = 3
	local beam = Util.part({ Size = Vector3.new(2, 220, 2), Position = w.stone.Position + Vector3.new(0, 110, 0), Material = M.Neon, Color = C(255, 230, 170), Transparency = 0.4, CanCollide = false, Parent = w.stone })
	beam.CastShadow = false
end

local OAK = { C(96, 160, 66), C(78, 142, 56), C(116, 176, 78), C(132, 186, 86) }
local PINE = { C(46, 98, 62), C(56, 112, 70), C(40, 88, 58) }
local TREES = { "Tree1", "Tree2", "Tree3", "Tree4" }
local function tree(pos, scale, folder)
	local s = scale
	local mesh = Assets.get("World", TREES[math.random(1, #TREES)])
	if mesh then
		for _, p in ipairs(Assets.parts(mesh)) do
			p.CanCollide = false
		end
		if mesh:IsA("BasePart") then
			mesh.Size = mesh.Size * s
		else
			mesh:ScaleTo(mesh:GetScale() * s)
		end
		Assets.place(mesh, CFrame.new(pos) * CFrame.Angles(0, math.random() * 6.28, 0), folder)
		return Util.cylinder(pos - Vector3.new(0, 1, 0), 10 * s, 1 * s, { Transparency = 1, Parent = folder })
	end
	if math.random() < 0.3 then
		-- a pine: a straight trunk and tiers that narrow to a point
		local trunk = Util.cylinder(pos - Vector3.new(0, 1, 0), 16 * s, 0.8 * s, { Material = M.Wood, Color = C(92, 62, 40), Parent = folder })
		for k = 0, 4 do
			Util.cylinder(pos + Vector3.new(0, (5 + k * 2.6) * s, 0), 2.4 * s, (5.2 - k * 0.95) * s, { Material = M.SmoothPlastic, Color = PINE[k % 3 + 1], CanCollide = false, Parent = trunk })
		end
		return trunk
	end
	local trunk = Util.cylinder(pos - Vector3.new(0, 1, 0), 9 * s, 1.1 * s, { Material = M.Wood, Color = C(104, 72, 46), Parent = folder })
	-- a couple of branches, then a soft cluster of round crowns
	for b = 1, 2 do
		Util.part({ Size = Vector3.new(0.5 * s, 4 * s, 0.5 * s), CFrame = CFrame.new(pos + Vector3.new(0, 6.5 * s, 0)) * CFrame.Angles(0, b * 2.6, 0.7) * CFrame.new(0, 1.8 * s, 0),
			Material = M.Wood, Color = C(96, 66, 42), Parent = trunk })
	end
	for k = 1, 5 do
		local o = Vector3.new((math.random() - 0.5) * 6 * s, (8.5 + math.random() * 4) * s, (math.random() - 0.5) * 6 * s)
		Util.ball(pos + o, (2.8 + math.random() * 1.8) * s, { Material = M.SmoothPlastic, Color = OAK[math.random(1, #OAK)], CanCollide = false, Parent = trunk })
	end
	return trunk
end

local function woods()
	local f = Util.folder("Trees", workspace)
	local avoid = { World.TOWER, World.VILLAGE, World.HOLLOW, World.LAKE, World.WARDS[1], World.WARDS[2], World.WARDS[3], World.COTTAGE, World.RUINS, World.STONES, World.COTTAGE + Vector3.new(-40, 0, 10) }
	local placed = 0
	while placed < 170 do
		local a, r = math.random() * math.pi * 2, 60 + math.random() * 470
		local p = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local ok = true
		for _, q in ipairs(avoid) do
			if (Vector3.new(q.X, 0, q.Z) - p).Magnitude < 75 then
				ok = false
			end
		end
		if ok then
			tree(p, 0.8 + math.random() * 0.7, f)
			placed = placed + 1
		end
	end
end

local function well(pos, f)
	local mesh = Assets.get("World", "Well")
	if mesh then
		Assets.place(mesh, CFrame.new(pos), f)
		return Util.part({ Name = "Well", Size = Vector3.new(6, 4, 6), Position = pos + Vector3.new(0, 3, 0), Transparency = 1, CanCollide = false, Parent = f })
	end
	Util.cylinder(pos, 3, 4, { Material = M.Cobblestone, Color = C(130, 126, 120), Parent = f })
	Util.cylinder(pos + Vector3.new(0, 2.2, 0), 1, 3.2, { Material = M.Glass, Color = C(40, 90, 130), Transparency = 0.3, Parent = f })
	for _, sx in ipairs({ -1, 1 }) do
		Util.part({ Size = Vector3.new(0.6, 7, 0.6), Position = pos + Vector3.new(sx * 3.4, 5.5, 0), Material = M.Wood, Color = C(90, 60, 38), Parent = f })
	end
	local roof = Util.part({ Name = "Well", Size = Vector3.new(9, 0.8, 6), CFrame = CFrame.new(pos + Vector3.new(0, 9, 0)), Material = M.WoodPlanks, Color = C(150, 60, 45), Parent = f })
	return roof
end

local function windmill(pos, f)
	local body = Assets.get("World", "Windmill")
	local sails = Assets.get("World", "WindmillSails")
	if body and sails and Models.MillHub then
		Assets.place(body, CFrame.new(pos), f)
		local hubCF = CFrame.new(pos + Models.MillHub.offset) * CFrame.Angles(0, Models.MillHub.yaw, 0)
		sails.Parent = f
		for _, p in ipairs(Assets.parts(sails)) do
			p.CanCollide = false
		end
		local hub = Util.part({ Name = "MillHub", Size = Vector3.new(3, 3, 3), CFrame = hubCF, Transparency = 1, CanCollide = false, Parent = f })
		World.mill = { hub = hub, hubCF = hubCF, meshSails = sails, sails = {}, angle = 0, boost = 0 }
		return hub
	end
	Util.cylinder(pos, 30, 7, { Material = M.Brick, Color = C(210, 200, 182), Parent = f })
	for i = 0, 3 do
		Util.cylinder(pos + Vector3.new(0, 30 + i * 2, 0), 2, 7.5 - i * 1.8, { Material = M.WoodPlanks, Color = C(130, 60, 45), Parent = f })
	end
	local hub = Util.part({ Name = "MillHub", Size = Vector3.new(2, 2, 2), Position = pos + Vector3.new(0, 26, 8), Material = M.Wood, Color = C(70, 46, 30), Parent = f })
	local sails = {}
	for i = 0, 3 do
		local s = Util.part({ Size = Vector3.new(4, 22, 0.4), Material = M.Fabric, Color = C(235, 228, 210), Parent = f })
		sails[#sails + 1] = { part = s, a = i * math.pi / 2 }
	end
	World.mill = { hub = hub, sails = sails, angle = 0, boost = 0 }
	return hub
end

local function lantern(pos, f)
	local mesh = Assets.get("World", "Lantern")
	if mesh then
		Assets.place(mesh, CFrame.new(pos) * CFrame.Angles(0, math.random() * 6.28, 0), f)
		local h = Assets.height(mesh)
		local glass = Util.part({ Size = Vector3.new(0.8, 1, 0.8), CFrame = mesh:GetPivot() * CFrame.new(0, h / 2 - 1.1, 0), Material = M.Glass, Color = C(255, 210, 140), Transparency = 1, CanCollide = false, Parent = f })
		local l = Instance.new("PointLight")
		l.Color = C(255, 176, 96)
		l.Range = 22
		l.Brightness = 1.6
		l.Enabled = false
		l.Parent = glass
		World.lanterns[#World.lanterns + 1] = { glass = glass, light = l, meshLamp = true }
		return
	end
	Util.part({ Size = Vector3.new(0.6, 9, 0.6), Position = pos + Vector3.new(0, 4.5, 0), Material = M.Wood, Color = C(60, 40, 26), Parent = f })
	local glass = Util.part({ Size = Vector3.new(1.4, 1.8, 1.4), Position = pos + Vector3.new(0, 8.4, 0), Material = M.Glass, Color = C(255, 210, 140), Transparency = 0.2, Parent = f })
	local l = Instance.new("PointLight")
	l.Color = C(255, 176, 96)
	l.Range = 22
	l.Brightness = 1.6
	l.Enabled = false
	l.Parent = glass
	World.lanterns[#World.lanterns + 1] = { glass = glass, light = l }
end

local function hollow()
	local f = Util.folder("CrownHollow", workspace)
	local H = World.HOLLOW
	for k = 1, 10 do
		local a = k / 10 * math.pi * 2
		local h = 12 + math.random() * 14
		Util.part({ Size = Vector3.new(4, h, 4), CFrame = CFrame.new(H + Vector3.new(math.cos(a) * 52, h / 2 - 1, math.sin(a) * 52)) * CFrame.Angles((math.random() - 0.5) * 0.3, a, (math.random() - 0.5) * 0.3),
			Material = M.Slate, Color = C(70, 66, 76), Parent = f })
	end
	-- the throne
	Util.part({ Size = Vector3.new(14, 3, 10), Position = H + Vector3.new(0, 1.5, -30), Material = M.Slate, Color = C(50, 46, 58), Parent = f })
	Util.part({ Size = Vector3.new(10, 16, 2), Position = H + Vector3.new(0, 11, -34), Material = M.Slate, Color = C(44, 40, 52), Parent = f })
	-- dead trees
	for k = 1, 14 do
		local a, r = math.random() * math.pi * 2, 66 + math.random() * 26
		local p = H + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local t = Util.cylinder(p - Vector3.new(0, 1, 0), 12, 0.9, { Material = M.Wood, Color = C(50, 40, 36), Parent = f })
		for b = 1, 2 do
			Util.part({ Size = Vector3.new(0.6, 6, 0.6), CFrame = CFrame.new(p + Vector3.new(0, 7 + b * 2, 0)) * CFrame.Angles(0, math.random() * 6, 0.9) * CFrame.new(0, 3, 0),
				Material = M.Wood, Color = C(50, 40, 36), Parent = t })
		end
	end
	local glow = Util.part({ Size = Vector3.new(1, 1, 1), Position = H + Vector3.new(0, 6, -30), Transparency = 1, CanCollide = false, Parent = f })
	local l = Instance.new("PointLight")
	l.Color = C(180, 110, 255)
	l.Range = 50
	l.Brightness = 2
	l.Parent = glow
end

local function atmosphere()
	local T = workspace.Terrain
	T:SetMaterialColor(M.Grass, C(110, 172, 74))
	T:SetMaterialColor(M.Ground, C(138, 108, 74))
	T:SetMaterialColor(M.Sand, C(218, 200, 154))
	T:SetMaterialColor(M.Slate, C(92, 88, 102))
	T:SetMaterialColor(M.Mud, C(70, 56, 44))
	T.WaterColor = C(46, 112, 140)
	T.WaterTransparency = 0.55
	T.WaterReflectance = 0.5
	T.WaterWaveSize = 0.12
	T.WaterWaveSpeed = 8
	Lighting.ShadowSoftness = 0.3
	Lighting.Ambient = C(62, 60, 74)
	Lighting.ColorShift_Top = C(255, 236, 210)
	Lighting.ExposureCompensation = 0.1
	local dof = Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 60
	dof.InFocusRadius = 90
	dof.NearIntensity = 0
	dof.Parent = Lighting
	Lighting.ClockTime = 8
	Lighting.Brightness = 2.2
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.OutdoorAmbient = C(120, 120, 130)
	Lighting.GlobalShadows = true
	local a = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	a.Density = 0.32
	a.Offset = 0.2
	a.Color = C(200, 214, 230)
	a.Decay = C(110, 120, 140)
	a.Glare = 0.4
	a.Haze = 1.4
	a.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.12
	cc.Contrast = 0.06
	cc.TintColor = C(255, 248, 236)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Parent = Lighting
end

function World.isNight()
	local t = Lighting.ClockTime
	return t < 6.2 or t > 19.2
end

function World.build()
	atmosphere()
	pcall(function()
		workspace.Terrain.Decoration = true
	end)
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.55
	clouds.Color = C(255, 255, 255)
	clouds.Parent = workspace.Terrain
	terrain()
	tower()
	wards()
	woods()
	hollow()
	local vf = Util.folder("Brookhollow", workspace)
	World.wellPart = well(World.VILLAGE, vf)
	World.millHub = windmill(World.VILLAGE + Vector3.new(70, 0, -55), vf)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		lantern(World.VILLAGE + Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24), vf)
	end
	for i = 1, 6 do
		lantern(World.VILLAGE:Lerp(World.TOWER, i / 7) + Vector3.new(7, 0, 0), vf)
	end

	-- a slow day: a full cycle every 20 minutes; lanterns light at dusk; the mill turns
	local DAY = 20 * 60
	RunService.Heartbeat:Connect(function(dt)
		Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / DAY) % 24
		local night = World.isNight()
		if night ~= World._night then
			World._night = night
			for _, l in ipairs(World.lanterns) do
				l.light.Enabled = night
				l.glass.Material = night and M.Neon or M.Glass
				if l.meshLamp then
					l.glass.Transparency = night and 0.35 or 1
				end
			end
		end
		local m = World.mill
		if m then
			m.boost = m.boost * math.exp(-dt * 0.5)
			m.angle = m.angle + dt * (0.5 + m.boost)
			if m.meshSails then
				local cf = m.hubCF * CFrame.Angles(0, 0, -m.angle)
				if m.meshSails:IsA("BasePart") then
					m.meshSails.CFrame = cf
				else
					m.meshSails:PivotTo(cf)
				end
			end
			local hubCF = CFrame.new(m.hub.Position, m.hub.Position + Vector3.new(0, 0, 1))
			for _, s in ipairs(m.sails) do
				s.part.CFrame = hubCF * CFrame.Angles(0, 0, m.angle + s.a) * CFrame.new(0, 11.5, -0.5)
			end
		end
	end)
end

return World
