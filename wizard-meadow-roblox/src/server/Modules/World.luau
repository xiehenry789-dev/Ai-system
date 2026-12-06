-- Builds Meadowvale's working parts on top of the browser game's own world (Land, Blocks and
-- each player's Land meshes): the Old Tower, the ward stones, the well, the windmill and its
-- turning sails, the lanterns that light at dusk, and the day going by.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Util = require(script.Parent.Util)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared:WaitForChild("Models"))
local Places = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")).Places
local WD = require(Shared:WaitForChild("WorldData"))
local Ground = require(Shared:WaitForChild("Ground"))
local Blocks = require(script.Parent.Blocks)

local World = {}
World.TOWER = Places.tower
World.VILLAGE = Places.village
World.HOLLOW = Places.hollow
World.LAKE = Places.lake
World.WARDS = Places.wards
World.COTTAGE = Places.cottage
World.RUINS = Places.ruins
World.STONES = Places.stones
World.CAMPS = Places.camps
World.EASTMERE = Places.eastmere
World.RIFT = Places.rift
World.wardParts = {}
World.lanterns = {}
World.trees = {}

local C = Color3.fromRGB
local M = Enum.Material

local function tower()
	local f = Util.folder("OldTower", workspace)
	local base = World.TOWER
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
	Util.mark("World", "OldTower", CFrame.new(base), f, { standIns = { f } })
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Places.start + Vector3.new(0, 0.5, 0)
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

local function well(pos, f)
	local wf = Util.folder("WellParts", f)
	local function done(roof)
		Util.mark("World", "Well", CFrame.new(pos), f, { standIns = { wf } })
		return roof
	end
	f = wf
	Util.cylinder(pos, 3, 4, { Material = M.Cobblestone, Color = C(130, 126, 120), Parent = f })
	Util.cylinder(pos + Vector3.new(0, 2.2, 0), 1, 3.2, { Material = M.Glass, Color = C(40, 90, 130), Transparency = 0.3, Parent = f })
	for _, sx in ipairs({ -1, 1 }) do
		Util.part({ Size = Vector3.new(0.6, 7, 0.6), Position = pos + Vector3.new(sx * 3.4, 5.5, 0), Material = M.Wood, Color = C(90, 60, 38), Parent = f })
	end
	local roof = Util.part({ Name = "Well", Size = Vector3.new(9, 0.8, 6), CFrame = CFrame.new(pos + Vector3.new(0, 9, 0)), Material = M.WoodPlanks, Color = C(150, 60, 45), Parent = f })
	return done(roof)
end

local function windmill(pos, f)
	local mf = Util.folder("MillParts", f)
	f = mf
	Util.cylinder(pos, 30, 7, { Material = M.Brick, Color = C(210, 200, 182), Parent = f })
	for i = 0, 3 do
		Util.cylinder(pos + Vector3.new(0, 30 + i * 2, 0), 2, 7.5 - i * 1.8, { Material = M.WoodPlanks, Color = C(130, 60, 45), Parent = f })
	end
	local hubCF = Models.MillHub and (CFrame.new(pos + Models.MillHub.offset) * CFrame.Angles(0, Models.MillHub.yaw, 0)) or CFrame.new(pos + Vector3.new(0, 26, 8))
	local hub = Util.part({ Name = "MillHub", Size = Vector3.new(2, 2, 2), CFrame = hubCF, Material = M.Wood, Color = C(70, 46, 30), Parent = f })
	local sails = {}
	for i = 0, 3 do
		local s = Util.part({ Size = Vector3.new(4, 22, 0.4), Material = M.Fabric, Color = C(235, 228, 210), Parent = f })
		sails[#sails + 1] = { part = s, a = i * math.pi / 2 }
	end
	World.mill = { hub = hub, hubCF = hubCF, sails = sails, angle = 0, boost = 0 }
	local sailParts = {}
	for _, s in ipairs(sails) do
		sailParts[#sailParts + 1] = s.part
	end
	sailParts[#sailParts + 1] = hub
	Util.mark("World", "Windmill", CFrame.new(pos), f.Parent, { standIns = { f } })
	Util.mark("World", "WindmillSails", hubCF, f.Parent, { weldTo = hub, center = true, standIns = sailParts })
	return hub
end

local function lantern(pos, f)
	local post = Util.part({ Size = Vector3.new(0.6, 9, 0.6), Position = pos + Vector3.new(0, 4.5, 0), Material = M.Wood, Color = C(60, 40, 26), Parent = f })
	local glass = Util.part({ Size = Vector3.new(0.9, 1.1, 0.9), Position = pos + Vector3.new(0, 6.6, 0), Material = M.Glass, Color = C(255, 210, 140), Transparency = 0.2, Parent = f })
	local l = Instance.new("PointLight")
	l.Color = C(255, 176, 96)
	l.Range = 22
	l.Brightness = 1.6
	l.Enabled = false
	l.Parent = glass
	World.lanterns[#World.lanterns + 1] = { glass = glass, light = l }
	Util.mark("World", "Lantern", CFrame.new(pos), f, { standIns = { post } })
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

function World.addLantern(pos, f)
	lantern(pos, f)
end

function World.isNight()
	local t = Lighting.ClockTime
	return t < 6.2 or t > 19.2
end

-- the buildings and the trees' trunks, from the browser game's own blocks
function World.buildBlocks()
	Blocks.build()
	Blocks.buildShapes()
	World.trees = Blocks.trees
end

function World.build()
	atmosphere()
	workspace.Terrain:Clear()
	pcall(function()
		workspace.Terrain.Decoration = true
	end)
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.55
	clouds.Color = C(255, 255, 255)
	clouds.Parent = workspace.Terrain
	tower()
	wards()
	local vf = Util.folder("Meadow", workspace)
	World.wellPart = well(Places.well, vf)
	World.millHub = windmill(Places.mill, vf)
	-- the browser game's lanterns, every one of them
	local lf = Util.folder("Lanterns", workspace)
	for _, p in ipairs(WD.lamps) do
		lantern(Vector3.new(p.X, Ground.h(p.X, p.Z), p.Z), lf)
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
			-- the hub turns; the sails (and the original's sails, welded to it) turn with it
			m.hub.CFrame = m.hubCF * CFrame.Angles(0, 0, -m.angle)
			local hubCF = m.hub.CFrame
			for _, s in ipairs(m.sails) do
				s.part.CFrame = hubCF * CFrame.Angles(0, 0, m.angle + s.a) * CFrame.new(0, 11.5, -0.5)
			end
		end
	end)
end

return World
