-- The staff in your hand, as the browser game draws it: the game's own staff (with the sleeve
-- and hand) held low on the right, the same bob and sway as you walk and turn, and the same
-- cast: a short wind-up, a thrust forward, a little recoil, and the orb flaring in the colour of
-- the spell. Positions are the browser game's, in metres, times 3 for studs.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Looks = require(script.Parent:WaitForChild("Looks"))
local Movement = require(script.Parent:WaitForChild("Movement"))
local Models = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"))

local Viewmodel = { visible = true }
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local S = 3
local ORB = Models.StaffOrb or Vector3.new(0, 2, 0)

local model = Instance.new("Model")
model.Name = "Staff"

local function piece(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- the orb, its glow and its light: these take the colour of the chosen spell
local orb = piece({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.29, Material = Enum.Material.Neon, Color = C(255, 140, 50) })
local glow = piece({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, Material = Enum.Material.Neon, Color = C(255, 140, 50), Transparency = 0.82 })
local light = Instance.new("PointLight")
light.Range = 10
light.Brightness = 0.5
light.Parent = orb
local fire = Instance.new("Fire")
fire.Size = 0.35
fire.Heat = 0.5
fire.Parent = orb

-- the browser game's staff; until it is built (or if it cannot be), a plain wooden one
local staff
local plain = {}
plain[1] = { part = piece({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 0.2, 0.2), Material = Enum.Material.Wood, Color = C(74, 44, 26) }), offset = CFrame.new(0, ORB.Y - 2.2, 0) * CFrame.Angles(0, 0, math.rad(90)) }
plain[2] = { part = piece({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.28, 0.28), Material = Enum.Material.Metal, Color = C(196, 150, 70) }), offset = CFrame.new(0, ORB.Y - 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)) }

local function useOriginal()
	staff = Looks.get("Characters", "Staff")
	if not staff then
		return
	end
	staff.CastShadow = false
	staff.Parent = model
	for _, p in ipairs(plain) do
		p.part:Destroy()
	end
	plain = {}
end

local castT, swap = 1, 1

function Viewmodel.setColor(color)
	orb.Color = color
	glow.Color = color
	light.Color = color
	fire.Color = color
	fire.SecondaryColor = color:Lerp(C(255, 255, 255), 0.5)
	swap = 0
end

-- the cast motion starts over
local Arts=require(script.Parent:WaitForChild("SpellArts"))
local current=1
function Viewmodel.cast(index)
	current=index or 1
	castT = 0
end

-- where spells leave from
function Viewmodel.tip()
	return orb.Position
end

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

function Viewmodel.start()
	task.spawn(useOriginal)
	RunService:BindToRenderStep("Staff", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local show = Viewmodel.visible and hum and hum.Health > 0 and camera.CameraType == Enum.CameraType.Custom
		model.Parent = show and camera or nil
		if not show then
			return
		end
		local st = Movement.state
		local m, b, t = st.move, st.bob, os.clock()
		-- held to the right, as far as the screen's shape allows
		local vs = camera.ViewportSize
		local tanH = math.tan(math.rad(camera.FieldOfView) / 2)
		local staffX = math.min(0.89, tanH * (vs.X / math.max(vs.Y, 1)) * 0.56 + 0.08)
		local px = staffX + math.cos(b) * 0.012 * m - st.yawVel * 0.35
		local py = -0.76 - math.clamp(st.vy, -8, 8) * 0.004 + math.sin(b * 2) * 0.014 * m + st.pitchVel * 0.25 + math.sin(t * 1.3) * 0.004
		local pz = -0.84
		local rx, ry, rz = -0.32, 0, 0.16 + math.cos(b) * 0.02 * m - st.yawVel * 0.8
		-- the cast: wind up, thrust, a little recoil
		if castT < 1 then
			castT = math.min(1, castT + dt * Arts.rate(current))
			local wind = math.sin(math.min(1, castT / 0.22) * math.pi * 0.5) * (1 - smooth(0.22, 0.4, castT))
			local thr = smooth(0.2, 0.38, castT) * (1 - smooth(0.5, 1, castT))
			rx = rx + wind * 0.2 - thr * 0.8
			py = py + wind * 0.05 + thr * 0.04
			pz = pz - thr * 0.2 - wind * 0.02
			rz = rz - thr * 0.12
			px = px - thr * 0.05
			local rc = castT > 0.4 and math.sin((castT - 0.4) * 16) * math.exp(-(castT - 0.4) * 7) or 0
			local x,y,z,pitch,yaw,roll=Arts.pose(current,castT)
			px,py,pz=px+x,py+y,pz+z
			rx,ry,rz=rx+pitch,ry+yaw,rz+roll
			rx = rx + rc * 0.09
			pz = pz + rc * 0.015
		end
		-- changing spell: the staff dips and comes back up
		if swap < 1 then
			swap = math.min(1, swap + dt * 3.2)
			local dp = math.sin(swap * math.pi)
			py = py - dp * 0.34
			rx = rx - dp * 0.18
			rz = rz + dp * 0.1
		end
		local cf = camera.CFrame * CFrame.new(px * S, py * S, pz * S) * CFrame.Angles(rx, ry, rz)
		if staff then
			staff.CFrame = cf * CFrame.new(Looks.offset("Characters", "Staff"))
		end
		for _, p in ipairs(plain) do
			p.part.CFrame = cf * p.offset
		end
		-- the orb pulses, and flares when you cast
		local pulse = 1 + math.sin(t * 3.1) * 0.06
		local flare = castT < 1 and math.sin(math.min(1, castT * 1.6) * math.pi) or 0
		local orbCF = cf * CFrame.new(ORB)
		orb.CFrame = orbCF
		orb.Size = Vector3.one * 0.29 * (1 + flare * 0.6)
		glow.CFrame = orbCF
		glow.Size = Vector3.one * (0.21 * pulse * S + flare * 0.65)
		light.Brightness = (0.3 + flare * 2.4) * 1.5
	end)
end

return Viewmodel
