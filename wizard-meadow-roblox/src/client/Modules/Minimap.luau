-- A round minimap in the top right that turns with you: the tower, villages, ward stones
-- (lit ones glow), the hollow and the lake, with you as the arrow in the middle.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Minimap = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local SIZE, RANGE = 160, 380

function Minimap.build(parent, new)
	local holder = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(SIZE, SIZE), BackgroundTransparency = 1 }, parent)
	local map = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(92, 150, 70), BorderSizePixel = 0 }, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, map)
	new("UIStroke", { Color = C(60, 40, 24), Thickness = 3 }, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, holder)
	new("UIGradient", { Color = ColorSequence.new(C(120, 176, 88), C(80, 132, 62)), Rotation = 45 }, map)
	local P = Config.Places
	local marks = {}
	local function mark(pos, color, size, round)
		local m = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color, BorderSizePixel = 0 }, map)
		new("UICorner", { CornerRadius = round and UDim.new(1, 0) or UDim.new(0, 2) }, m)
		new("UIStroke", { Color = C(30, 20, 12), Thickness = 1 }, m)
		marks[#marks + 1] = { frame = m, pos = pos }
		return m
	end
	mark(P.lake, C(60, 120, 170), 34, true)
	mark(P.hollow, C(70, 50, 90), 30, true)
	for _, v in ipairs(Config.World.villages) do
		mark(v.pos, C(200, 120, 80), 12, false)
	end
	for _, w in ipairs(Config.World.ways) do
		mark(w.pos, C(106, 180, 255), 7, false).Rotation = 45
	end
	for _, g in ipairs(Config.Guardians) do
		mark(g.pos, C(255, 138, 58), 9, true)
	end
	mark(P.rift, C(150, 80, 255), 10, true)
	mark(P.tower, C(70, 84, 130), 10, true)
	mark(P.cottage, C(170, 70, 50), 7, false)
	mark(require(game:GetService("ReplicatedStorage").Shared.StarRules).Altar, C(111, 255, 233), 9, false).Rotation = 45
	mark(Config.Practice, C(146, 236, 110), 7, true)
	local wardMarks = {}
	for i, w in ipairs(P.wards) do
		wardMarks[i] = mark(w, C(120, 120, 130), 8, true)
	end
	for _, c in ipairs(P.camps) do
		mark(c, C(200, 60, 40), 6, true)
	end
	local atlas = require(game:GetService("ReplicatedStorage").Shared.Atlas)
	for _, g in pairs(atlas.gates) do
		mark(g.pos,C(193,117,255),11,true)
		mark(g.seal.pos,C(255,218,126),9,false).Rotation=45
	end
	for _, s in ipairs(atlas.camps) do mark(s.pos,C(225,74,56),6,true) end
	local north = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 16, TextColor3 = C(255, 246, 220), TextStrokeTransparency = 0.3, Text = "N" }, map)
	local arrow = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = Enum.Font.SourceSansBold, TextSize = 22, TextColor3 = C(255, 255, 255), TextStrokeTransparency = 0.2, Text = "▲" }, map)
	arrow.ZIndex = 5

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc = acc + dt
		if acc < 0.05 then
			return
		end
		acc = 0
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local look = camera.CFrame.LookVector
		local yaw = math.atan2(look.X, look.Z)
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local k = (SIZE / 2) / RANGE
		local function place(frame, world)
			local dx, dz = world.X - root.Position.X, world.Z - root.Position.Z
			-- turn the world so the way you face is up
			local rx = dx * cy - dz * sy
			local rz = dx * sy + dz * cy
			frame.Position = UDim2.fromOffset(SIZE / 2 - rx * k, SIZE / 2 - rz * k)
		end
		for _, m in ipairs(marks) do
			place(m.frame, m.pos)
		end
		place(north, root.Position + Vector3.new(0, 0, -RANGE * 0.85))
		local mask = player:GetAttribute("Wards") or 0
		for i, f in ipairs(wardMarks) do
			f.BackgroundColor3 = math.floor(mask / 2 ^ (i - 1)) % 2 == 1 and C(255, 214, 140) or C(120, 120, 130)
		end
	end)
	return holder
end

return Minimap
