-- The staff in your right hand, like the original: dark wood, brass bands, a crown of prongs
-- holding a burning orb in the colour of the chosen spell. It bobs as you walk, sways as you
-- look around, and kicks when you cast.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Assets = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Assets"))

local Viewmodel = { visible = true }
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local M = Enum.Material

local model = Instance.new("Model")
model.Name = "Staff"
local parts = {}
local function piece(size, offset, props)
	local p = Instance.new("Part")
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = model
	parts[#parts + 1] = { part = p, offset = offset }
	return p
end

-- the staff points up and a little forward; offsets are from the orb
piece(Vector3.new(3.4, 0.22, 0.22), CFrame.new(0, -2.0, 0) * CFrame.Angles(0, 0, math.rad(90)), { Shape = Enum.PartType.Cylinder, Material = M.Wood, Color = C(74, 44, 26) })
for _, y in ipairs({ -0.75, -1.1, -2.9 }) do
	piece(Vector3.new(0.12, 0.3, 0.3), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), { Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = C(196, 150, 70) })
end
for k = 0, 3 do
	local a = k / 4 * math.pi * 2
	piece(Vector3.new(0.12, 0.9, 0.12), CFrame.new(math.cos(a) * 0.22, -0.25, math.sin(a) * 0.22) * CFrame.Angles(math.sin(a) * -0.45, 0, math.cos(a) * 0.45), { Material = M.Wood, Color = C(60, 36, 20) })
end
local orb = piece(Vector3.new(0.5, 0.5, 0.5), CFrame.new(), { Shape = Enum.PartType.Ball, Material = M.Neon, Color = C(255, 140, 50) })
local halo = piece(Vector3.new(0.85, 0.85, 0.85), CFrame.new(), { Shape = Enum.PartType.Ball, Material = M.Neon, Color = C(255, 140, 50), Transparency = 0.75 })
local light = Instance.new("PointLight")
light.Range = 9
light.Brightness = 1.4
light.Parent = orb
local fire = Instance.new("Fire")
fire.Size = 1.2
fire.Heat = 3
fire.Parent = orb

local kick, bobT, lastLook = 0, 0, nil
local sway = Vector2.zero

function Viewmodel.setColor(color)
	orb.Color = color
	halo.Color = color
	light.Color = color
	fire.Color = color
	fire.SecondaryColor = color:Lerp(C(255, 255, 255), 0.5)
end

function Viewmodel.cast()
	kick = 1
end

-- where spells leave from
function Viewmodel.tip()
	return orb.Position
end

-- if the original staff (with its sleeve and hand) was imported, it replaces the wooden parts;
-- the glowing orb stays, so it still takes the colour of your spell
local original
local function useOriginal()
	if original or not Assets.has("Characters", "Staff") then
		return
	end
	original = Assets.get("Characters", "Staff")
	for _, p in ipairs(Assets.parts(original)) do
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	original.Parent = model
	for _, p in ipairs(parts) do
		if p.part ~= orb and p.part ~= halo then
			p.part.Transparency = 1
		end
	end
	local h = Assets.height(original)
	parts[#parts + 1] = { part = original, offset = CFrame.new(0, -h / 2 + 0.25, 0), model = not original:IsA("BasePart") }
	orb.Size = Vector3.one * 0.38
end

function Viewmodel.start()
	model.Parent = camera
	task.spawn(function()
		for _ = 1, 30 do
			useOriginal()
			if original then
				break
			end
			task.wait(1)
		end
	end)
	-- runs right after the camera moves, so the staff never lags behind your view
	RunService:BindToRenderStep("Staff", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local show = Viewmodel.visible and hum and hum.Health > 0 and camera.CameraType == Enum.CameraType.Custom
		model.Parent = show and camera or nil
		if not show then
			return
		end
		local speed = hum.MoveDirection.Magnitude * hum.WalkSpeed
		bobT = bobT + dt * (speed > 0.5 and 9 or 1.5)
		local amp = speed > 0.5 and 1 or 0.25
		-- sway follows how fast you turn
		local look = camera.CFrame.LookVector
		if lastLook then
			local d = camera.CFrame:VectorToObjectSpace(lastLook)
			sway = sway:Lerp(Vector2.new(math.clamp(d.X * 6, -0.3, 0.3), math.clamp(d.Y * 6, -0.3, 0.3)), math.min(1, dt * 10))
		end
		lastLook = look
		kick = math.max(0, kick - dt * 5)
		local k = kick * kick
		local base = camera.CFrame
			* CFrame.new(1.25 + sway.X + math.cos(bobT) * 0.04 * amp, -1.05 + sway.Y + math.abs(math.sin(bobT)) * 0.06 * amp - k * 0.1, -2.4 - k * 0.35)
			* CFrame.Angles(math.rad(18 + k * 14), math.rad(-6), math.rad(-12))
		for _, p in ipairs(parts) do
			if p.model then
				p.part:PivotTo(base * p.offset)
			else
				p.part.CFrame = base * p.offset
			end
		end
		halo.Size = Vector3.one * (0.8 + math.sin(os.clock() * 6) * 0.06 + k * 0.5)
	end)
end

return Viewmodel
