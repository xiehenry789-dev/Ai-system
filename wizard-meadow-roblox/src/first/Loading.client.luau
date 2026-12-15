-- The loading screen. It replaces Roblox's own, stays up while the server raises the world,
-- names what is being built, and fades away when Meadowvale is ready.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedFirst:RemoveDefaultLoadingScreen()
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PARCH, GOLD, INK = C(242, 230, 202), C(232, 190, 100), C(20, 14, 10)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local gui = new("ScreenGui", { Name = "Loading", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 100 }, player:WaitForChild("PlayerGui"))
local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(12, 14, 22), BorderSizePixel = 0 }, gui)
new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(28, 34, 58)), ColorSequenceKeypoint.new(0.55, C(14, 16, 28)), ColorSequenceKeypoint.new(1, C(6, 6, 10)) }), Rotation = 90 }, bg)

-- a field of slow stars, and a low line of hills
local stars = {}
for i = 1, 70 do
	local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(math.random(), math.random() * 0.62), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = C(255, 246, 220), BorderSizePixel = 0 }, bg)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, s)
	stars[i] = { frame = s, phase = math.random() * 6, speed = 0.6 + math.random() * 1.4 }
end
for k = 1, 3 do
	local hill = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.2 + k * 0.25, 0.74 + k * 0.03), Size = UDim2.fromScale(0.9, 0.7), BackgroundColor3 = C(14 + k * 6, 22 + k * 8, 18 + k * 4), BorderSizePixel = 0 }, bg)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, hill)
end

-- the tower on the horizon, with one lit window
local tower = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.73, 0.8), Size = UDim2.fromOffset(46, 170), BackgroundColor3 = C(16, 18, 26), BorderSizePixel = 0 }, bg)
local roof = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(44, 44), Rotation = 45, BackgroundColor3 = C(16, 18, 26), BorderSizePixel = 0 }, tower)
roof.Position = UDim2.new(0.5, 0, 0, 22)
local window = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.fromOffset(8, 14), BackgroundColor3 = C(255, 200, 110), BorderSizePixel = 0 }, tower)

-- title, a turning rune, the bar and what is happening
local center = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(560, 300), BackgroundTransparency = 1 }, bg)
local scale = new("UIScale", {}, center)
local title = new("TextLabel", { Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 64, TextColor3 = PARCH, Text = "Wizard Meadow" }, center)
new("UIStroke", { Color = INK, Thickness = 2 }, title)
new("UIGradient", { Color = ColorSequence.new(PARCH, GOLD), Rotation = 90 }, title)
local rune = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(280, 124), Size = UDim2.fromOffset(54, 54), BackgroundTransparency = 1 }, center)
new("UIStroke", { Color = GOLD, Thickness = 2, Transparency = 0.2 }, rune)
local rune2 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, Rotation = 45 }, rune)
new("UIStroke", { Color = PARCH, Thickness = 1.5, Transparency = 0.3 }, rune2)
local core = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = C(255, 170, 80), BorderSizePixel = 0 }, rune)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, core)

local barBg = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(280, 182), Size = UDim2.fromOffset(380, 8), BackgroundColor3 = C(40, 30, 22), BorderSizePixel = 0 }, center)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, barBg)
new("UIStroke", { Color = C(120, 90, 54), Thickness = 1 }, barBg)
local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, barBg)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
new("UIGradient", { Color = ColorSequence.new(C(255, 220, 150), C(220, 140, 60)) }, bar)
local status = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(280, 200), Size = UDim2.fromOffset(500, 22), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, TextSize = 16, TextColor3 = PARCH, Text = "Opening the old maps..." }, center)
local hint = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.new(0.9, 0, 0, 42), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, TextSize = 15, TextColor3 = C(200, 190, 170), TextWrapped = true, TextTransparency = 0.1, Text = "" }, bg)

-- what the server is building, said the way the game would say it
local STAGES = {
	["Loading modules"] = "Opening the old maps...",
	["Progress"] = "Remembering where you left off...",
	["World"] = "Raising the Old Tower and filling the lake...",
	["Scenery"] = "Scattering flowers and old stones...",
	["Houses"] = "Building Brookhollow, door by door...",
	["Villagers"] = "Waking the village...",
	["Well and windmill"] = "Turning the windmill...",
	["Monsters"] = "Something stirs in the dark...",
	["Spells"] = "Polishing the staff...",
	["Story"] = "Pip is on her way...",
	["Living world"] = "Lighting the lanterns and calling up the weather...",
	["Lore"] = "Hiding old letters where they were left...",
	["Rift"] = "Something tears at the edge of the world...",
}
local HINTS = {
	"Fire spreads to things that burn. Frost makes them stop moving. Lightning finds the next one.",
	"Doors open with E. So do drawers, beds, wells and most people.",
	"Sleep in a bed at night to wake up at sunrise, fully healed.",
	"The Hollow King slams the ground when you get close. Don't get close.",
	"Wolves hunt in packs. Freeze the first one and the rest come at you one at a time.",
	"Residents greet you when you walk in. Some are friendlier than others.",
}
local h = math.random(1, #HINTS)
hint.Text = HINTS[h]

local shown, t0 = 0, os.clock()
local conn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - t0
	local vs = bg.AbsoluteSize
	scale.Scale = math.max(0.1, math.min(1.25, vs.X / 590, vs.Y / 395))
	rune.Rotation = t * 40
	rune2.Rotation = 45 - t * 70
	core.Size = UDim2.fromOffset(10 + math.sin(t * 3) * 3, 10 + math.sin(t * 3) * 3)
	window.BackgroundTransparency = 0.1 + math.max(0, math.sin(t * 1.7)) * 0.3
	for _, s in ipairs(stars) do
		s.frame.BackgroundTransparency = 0.25 + (math.sin(t * s.speed + s.phase) + 1) * 0.35
	end
	-- the bar follows the server, but never jumps backwards
	local p = ReplicatedStorage:GetAttribute("LoadProgress") or 0
	if not game:IsLoaded() then
		p = math.min(p, 0.1)
	end
	shown = shown + (p - shown) * math.min(1, dt * 4)
	bar.Size = UDim2.fromScale(math.clamp(shown, 0.02, 1), 1)
	local stage = ReplicatedStorage:GetAttribute("LoadStage")
	if stage and not ReplicatedStorage:GetAttribute("WorldReady") then
		status.Text = STAGES[stage] or ("Preparing " .. string.lower(stage) .. "...")
	end
	if t > 6 and math.floor(t / 6) ~= h then
		h = math.floor(t / 6)
		hint.Text = HINTS[h % #HINTS + 1]
	end
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- Begin is registered in the final stage. Never allow a click to disappear during startup.
local waited = 0
while not ReplicatedStorage:GetAttribute("WorldReady") do
	waited = waited + task.wait(0.1)
end
if not player:FindFirstChild("leaderstats") then
	status.Text = "Finding your wizard..."
	player:WaitForChild("leaderstats", 20)
end
status.Text = "Ready."
task.wait(0.35)
conn:Disconnect()

-- fade everything out, then tell the game it can show the title screen
for _, d in ipairs(gui:GetDescendants()) do
	if d:IsA("GuiObject") then
		TweenService:Create(d, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
		end
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, TweenInfo.new(1.2), { Transparency = 1 }):Play()
	end
end
player:SetAttribute("LoadingDone", true)
task.wait(1.3)
gui:Destroy()
