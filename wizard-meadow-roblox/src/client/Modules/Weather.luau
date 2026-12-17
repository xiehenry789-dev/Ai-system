-- Rain around you when it rains, harder in a storm, with lightning flashing far off; and the
-- waypoint a signpost gives you: a tall beam of light over where you are going.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Weather = { waypoint = nil }
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

local cloud = Instance.new("Part")
cloud.Anchored = true
cloud.CanCollide = false
cloud.CanQuery = false
cloud.Transparency = 1
cloud.Size = Vector3.new(90, 1, 90)
local rain = Instance.new("ParticleEmitter")
rain.Color = ColorSequence.new(C(200, 214, 235))
rain.Transparency = NumberSequence.new(0.35)
rain.Size = NumberSequence.new(0.09)
rain.Squash = NumberSequence.new(-4)
rain.Speed = NumberRange.new(90, 110)
rain.Lifetime = NumberRange.new(0.6, 0.8)
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
rain.Rate = 0
rain.Parent = cloud
local flash = Instance.new("ColorCorrectionEffect")
flash.Parent = Lighting

local beam
function Weather.clearWaypoint()
	if beam then beam:Destroy() end
	beam=nil
	Weather.waypoint=nil
end

function Weather.setWaypoint(pos, label, viaRealm)
	-- A route into a dimension already leads through its shrine and gate.
	-- Keep the original destination so the guide resumes on the other side.
	if viaRealm and Weather.waypoint then
		local p=Weather.waypoint.pos
		if require(ReplicatedStorage.Shared.Ground).realmAt(p.X,p.Z)==viaRealm then return end
	end
	Weather.clearWaypoint()
	beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = C(255, 214, 140)
	beam.Transparency = 0.35
	beam.Size = Vector3.new(2, 300, 2)
	beam.Position = pos + Vector3.new(0, 150, 0)
	beam.Parent = workspace
	Weather.waypoint = { pos = pos, label = label }
end

function Weather.start()
	cloud.Parent = workspace
	local nextFlash = os.clock() + 8
	RunService.RenderStepped:Connect(function()
		local kind = ReplicatedStorage:GetAttribute("Weather") or "clear"
		cloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 40, 0))
		rain.Rate = kind == "storm" and 1400 or kind == "rain" and 700 or 0
		if kind == "storm" and os.clock() > nextFlash then
			nextFlash = os.clock() + 5 + math.random() * 12
			flash.Brightness = 0.5
			TweenService:Create(flash, TweenInfo.new(0.4), { Brightness = 0 }):Play()
		end
		-- the waypoint goes out when you arrive
		if Weather.waypoint then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(Weather.waypoint.pos.X, 0, Weather.waypoint.pos.Z)).Magnitude < 25 then
				Weather.clearWaypoint()
			end
		end
	end)
end

return Weather
