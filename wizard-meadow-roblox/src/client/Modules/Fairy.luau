-- Pip, a small fairy with pink hair, a leaf-green dress and four glassy wings, who floats
-- just ahead of you on the left so you can always see her.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Assets = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Assets"))

local Fairy = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local M = Enum.Material

local model = Instance.new("Model")
model.Name = "Pip"
local parts = {}
local function piece(shape, size, offset, color, props)
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = M.SmoothPlastic
	p.Color = color
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	p.Parent = model
	parts[#parts + 1] = { part = p, offset = offset }
	return p
end
local BALL, BLOCK = Enum.PartType.Ball, Enum.PartType.Block
local skin, dress, hair = C(255, 220, 192), C(122, 208, 122), C(255, 122, 184)
piece(BALL, Vector3.one * 0.42, CFrame.new(0, 0.34, 0), skin) -- head
piece(BALL, Vector3.one * 0.46, CFrame.new(0, 0.38, 0.03), hair, { Transparency = 0.02 }) -- hair, a little behind
piece(BALL, Vector3.one * 0.2, CFrame.new(0, 0.6, 0.12), hair) -- bun
piece(BALL, Vector3.new(0.34, 0.5, 0.3), CFrame.new(0, 0, 0), dress) -- dress
piece(BALL, Vector3.one * 0.07, CFrame.new(-0.08, 0.36, -0.19), C(30, 20, 30))
piece(BALL, Vector3.one * 0.07, CFrame.new(0.08, 0.36, -0.19), C(30, 20, 30))
local wings = {}
for _, w in ipairs({ { -1, 0.12, 0.9 }, { 1, 0.12, 0.9 }, { -1, -0.12, 0.6 }, { 1, -0.12, 0.6 } }) do
	local p = piece(BLOCK, Vector3.new(w[3], w[3] * 0.55, 0.03), CFrame.new(), C(220, 240, 255), { Material = M.Glass, Transparency = 0.45 })
	wings[#wings + 1] = { part = p, side = w[1], y = w[2], len = w[3] }
end
local glow = piece(BALL, Vector3.one * 1.1, CFrame.new(0, 0.1, 0), C(255, 200, 230), { Material = M.Neon, Transparency = 0.85 })
local light = Instance.new("PointLight")
light.Color = C(255, 200, 230)
light.Range = 8
light.Brightness = 1
light.Parent = glow

local pos = nil
Fairy.visible = true

-- if the original Pip was imported, she replaces this stand-in (twice her size, so you can see her)
local original
local function useOriginal()
	if original or not Assets.has("Characters", "Pip") then
		return
	end
	original = Assets.get("Characters", "Pip")
	for _, p in ipairs(Assets.parts(original)) do
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
	end
	if original:IsA("BasePart") then
		original.Size = original.Size * 2
	else
		original:ScaleTo(original:GetScale() * 2)
	end
	original.Parent = model
	for _, p in ipairs(parts) do
		if p.part ~= glow then
			p.part.Transparency = 1
		end
	end
	for _, w in ipairs(wings) do
		w.part.Transparency = 1
	end
end

function Fairy.start()
	task.spawn(function()
		for _ = 1, 30 do
			useOriginal()
			if original then
				break
			end
			task.wait(1)
		end
	end)
	RunService:BindToRenderStep("Pip", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		model.Parent = (Fairy.visible and head) and workspace or nil
		if not head or not Fairy.visible then
			return
		end
		local t = os.clock()
		local cf = camera.CFrame
		local want = (cf * CFrame.new(-2.6, 0.5 + math.sin(t * 1.8) * 0.25, -6.5)).Position
		pos = pos and pos:Lerp(want, math.min(1, dt * 3)) or want
		-- she faces you
		local body = CFrame.lookAt(pos, cf.Position)
		for _, p in ipairs(parts) do
			p.part.CFrame = body * p.offset
		end
		if original then
			-- she faces you, with a little sway as she hovers
			local cfp = body * CFrame.Angles(0, math.pi, math.sin(t * 3) * 0.08)
			if original:IsA("BasePart") then
				original.CFrame = cfp
			else
				original:PivotTo(cfp)
			end
		end
		local flap = math.sin(t * 28) * 0.7
		for _, w in ipairs(wings) do
			w.part.CFrame = body * CFrame.new(w.side * 0.12, w.y + 0.1, 0.2) * CFrame.Angles(0, w.side * (0.5 + flap), w.side * 0.35) * CFrame.new(w.side * w.len / 2, 0, 0)
		end
	end)
end

return Fairy
