-- Stepping into a realm: its name comes up, the air changes (white haze in the tundra, red smoke
-- in the Ember Wastes, green murk in the swamp, thin bright air above the clouds, the dark of the
-- caverns), and the realm's own weather drifts round you: snow, embers, blowing sand, spores,
-- fireflies, crystal motes, mist, feathers on the wind. Back in the meadow it all clears.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))

local Atlas = require(Shared:WaitForChild("Atlas"))
local Biomes = { current = 1 }
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

-- what drifts in the air of each realm (by biome key)
local DRIFT = {
	snow = { color = C(255, 255, 255), size = 0.35, speed = 6, dir = Vector3.new(0.3, -1, 0.1), rate = 160, tex = "rbxasset://textures/particles/sparkles_main.dds" },
	lava = { color = C(255, 120, 40), size = 0.25, speed = 4, dir = Vector3.new(0.1, 1, 0), rate = 60, tex = "rbxasset://textures/particles/fire_sparks_main.dds", glow = true },
	caldera = { color = C(255, 90, 30), size = 0.3, speed = 5, dir = Vector3.new(0.1, 1, 0.1), rate = 90, tex = "rbxasset://textures/particles/fire_sparks_main.dds", glow = true },
	desert = { color = C(232, 200, 140), size = 0.5, speed = 18, dir = Vector3.new(1, -0.1, 0.2), rate = 90, tex = "rbxasset://textures/particles/smoke_main.dds" },
	swamp = { color = C(190, 255, 120), size = 0.25, speed = 1, dir = Vector3.new(0, 0.2, 0), rate = 30, tex = "rbxasset://textures/particles/sparkles_main.dds", glow = true },
	jungle = { color = C(220, 255, 140), size = 0.22, speed = 1, dir = Vector3.new(0, 0.2, 0), rate = 35, tex = "rbxasset://textures/particles/sparkles_main.dds", glow = true },
	fungal = { color = C(190, 140, 255), size = 0.35, speed = 1.5, dir = Vector3.new(0, 0.4, 0), rate = 70, tex = "rbxasset://textures/particles/sparkles_main.dds", glow = true },
	crystal = { color = C(200, 230, 255), size = 0.3, speed = 1.5, dir = Vector3.new(0, 0.5, 0), rate = 50, tex = "rbxasset://textures/particles/sparkles_main.dds", glow = true },
	haunted = { color = C(170, 180, 210), size = 2.5, speed = 2, dir = Vector3.new(1, 0, 0.3), rate = 25, tex = "rbxasset://textures/particles/smoke_main.dds" },
	sky = { color = C(255, 255, 255), size = 0.4, speed = 22, dir = Vector3.new(1, 0.1, 0), rate = 40, tex = "rbxasset://textures/particles/smoke_main.dds" },
	coast = { color = C(255, 255, 255), size = 0.3, speed = 8, dir = Vector3.new(1, 0.2, 0.3), rate = 25, tex = "rbxasset://textures/particles/sparkles_main.dds" },
	canyon = { color = C(210, 140, 90), size = 0.6, speed = 14, dir = Vector3.new(1, 0, -0.2), rate = 50, tex = "rbxasset://textures/particles/smoke_main.dds" },
}

function Biomes.start(HUD)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "RealmTint"
	cc.Parent = Lighting
	local base = atmo and { Color = atmo.Color, Decay = atmo.Decay, Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare } or nil
	-- the weather that follows you about
	local drift = Instance.new("Part")
	drift.Name = "RealmDrift"
	drift.Anchored = true
	drift.CanCollide = false
	drift.CanQuery = false
	drift.CanTouch = false
	drift.Transparency = 1
	drift.Size = Vector3.new(120, 1, 120)
	drift.Parent = camera
	local pe = Instance.new("ParticleEmitter")
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Lifetime = NumberRange.new(5, 8)
	pe.Rate = 0
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.2), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	pe.Parent = drift
	RunService.RenderStepped:Connect(function()
		drift.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 20, 0))
	end)
	local shown = {}
	local function enter(ri)
		local realm = Ground.realms[ri]
		atmo = atmo or Lighting:FindFirstChildOfClass("Atmosphere")
		if ri == 1 then
			HUD.showBanner(HUD.banner, "Meadowvale", C(235, 214, 160))
			if atmo and base then
				TweenService:Create(atmo, TweenInfo.new(3), base):Play()
			end
			TweenService:Create(cc, TweenInfo.new(3), { TintColor = C(255, 255, 255), Brightness = 0, Saturation = 0, Contrast = 0 }):Play()
			pe.Rate = 0
			Biomes.drift=nil
			return
		end
		local b = W.biomes[realm.members[1]]
		HUD.showBanner(HUD.banner, realm.name, C(235, 214, 160))
		HUD.showBanner(HUD.banner2, realm.sub, C(242, 230, 202))
		if not shown[ri] then
			shown[ri] = true
			HUD.message("You have entered " .. realm.name .. ".", C(235, 214, 160))
		end
		local fog = b.fog
		if atmo and base then
			if realm.kind == "under" then
				TweenService:Create(atmo, TweenInfo.new(3), { Color = fog:Lerp(C(0, 0, 0), 0.75), Decay = C(6, 4, 12), Density = 0.5, Haze = 2.5, Glare = 0 }):Play()
			elseif realm.kind == "sky" then
				TweenService:Create(atmo, TweenInfo.new(3), { Color = C(220, 236, 255), Decay = C(150, 190, 240), Density = 0.18, Haze = 0.4, Glare = 0.8 }):Play()
			else
				TweenService:Create(atmo, TweenInfo.new(3), { Color = fog, Decay = fog:Lerp(C(30, 30, 40), 0.5), Density = 0.38, Haze = 1.6, Glare = 0.3 }):Play()
			end
		end
		TweenService:Create(cc, TweenInfo.new(3), {
			TintColor = fog:Lerp(C(255, 255, 255), realm.kind == "under" and 0.4 or 0.65),
			Brightness = realm.kind == "under" and -0.05 or realm.kind == "sky" and 0.04 or 0,
			Saturation = realm.kind == "under" and -0.1 or 0.08,
			Contrast = realm.kind == "under" and 0.12 or 0.04,
		}):Play()
		Biomes.drift = nil
	end
	-- the weather of whichever of the realm's lands you are standing in
	local function setDrift(key)
		local d = DRIFT[key]
		if d then
			pe.Texture = d.tex
			pe.Color = ColorSequence.new(d.color)
			pe.Size = NumberSequence.new(d.size)
			pe.Speed = NumberRange.new(d.speed * 0.7, d.speed * 1.3)
			pe.Acceleration = d.dir * d.speed * 0.3
			pe.LightEmission = d.glow and 1 or 0
			pe.SpreadAngle = Vector2.new(25, 25)
			pe.Rate = require(script.Parent:WaitForChild("Perf")).low and d.rate * 0.3 or d.rate
			drift.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 20, 0))
		else
			pe.Rate = 0
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and HUD.play and HUD.play.Visible then
				local ri = Ground.realmAt(root.Position.X, root.Position.Z)
				if ri and ri ~= Biomes.current then
					Biomes.current = ri
					enter(ri)
				end
				local bi = Biomes.current > 1 and Ground.biome(root.Position.X, root.Position.Z) or 0
				local region = ri==1 and Atlas.zone(root.Position.X,root.Position.Z) or 0
				local zone = Atlas.zones[region]
				if region ~= (Biomes.region or 0) then
					Biomes.region=region
					if ri==1 then
						HUD.showBanner(HUD.banner,zone and zone[1] or "Meadowvale", C(255,224,168))
						-- how dangerous it is out here, and a warning when it is well beyond you
						local lv = zone and Atlas.levelAt(zone.center.X, zone.center.Z)
						if lv then
							local mine = player:GetAttribute("Level") or 1
							HUD.showBanner(HUD.banner2, "Creatures around level " .. lv .. (lv > mine + 8 and "  ·  dangerous for you" or ""), lv > mine + 8 and C(255, 150, 130) or C(242, 230, 202))
						end
						local white=C(255,255,255)
						TweenService:Create(cc,TweenInfo.new(2),{TintColor=zone and white:Lerp(zone[4],0.16) or white}):Play()
					end
				end
				local key = zone and zone[8] or (bi > 0 and W.biomes[bi].key or nil)
				if key ~= Biomes.drift then
					Biomes.drift = key
					setDrift(key)
				end
			end
		end
	end)
end

return Biomes
