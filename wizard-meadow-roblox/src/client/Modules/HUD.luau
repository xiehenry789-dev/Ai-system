-- The screen: health, level and experience, gold, the spell bar, the current objective,
-- messages, a fade to black, cutscene letterboxing, and Pip's tips.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local HUD = {}
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PARCH, INK, EDGE, RED = C(242, 230, 202), C(42, 26, 12), C(122, 90, 54), C(150, 44, 30)
local BODY, TITLE = Enum.Font.Merriweather, Enum.Font.Fantasy

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function parchment(frame)
	frame.BackgroundColor3 = PARCH
	frame.BorderSizePixel = 0
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, frame)
	new("UIStroke", { Color = EDGE, Thickness = 1.5 }, frame)
	return frame
end

local function bar(parent, pos, size, color)
	local bg = new("Frame", { Position = pos, Size = size, BackgroundColor3 = C(40, 28, 20), BorderSizePixel = 0 }, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, bg)
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, bg)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, fill)
	local label = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = BODY, TextSize = 13, TextColor3 = C(255, 246, 230), TextStrokeTransparency = 0.5, ZIndex = 3 }, bg)
	return fill, label
end

function HUD.build()
	local gui = new("ScreenGui", { Name = "WizardHUD", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	HUD.gui = gui

	-- bottom left: who you are
	local stats = parchment(new("Frame", { Position = UDim2.new(0, 16, 1, -96), Size = UDim2.fromOffset(260, 80) }, gui))
	HUD.level = new("TextLabel", { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(150, 20), BackgroundTransparency = 1, Font = TITLE, TextSize = 18, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = "Level 1" }, stats)
	HUD.gold = new("TextLabel", { Position = UDim2.fromOffset(140, 6), Size = UDim2.fromOffset(108, 20), BackgroundTransparency = 1, Font = BODY, TextSize = 14, TextColor3 = C(140, 96, 20), TextXAlignment = Enum.TextXAlignment.Right, Text = "0 gold" }, stats)
	HUD.hp, HUD.hpText = bar(stats, UDim2.fromOffset(12, 32), UDim2.fromOffset(236, 18), C(186, 46, 36))
	HUD.xp, HUD.xpText = bar(stats, UDim2.fromOffset(12, 56), UDim2.fromOffset(236, 12), C(220, 170, 70))
	HUD.xpText.TextSize = 10

	-- bottom centre: spells
	local spellbar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(5 * 76, 72), BackgroundTransparency = 1 }, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, spellbar)
	HUD.slots = {}
	for i, s in ipairs(Config.Spells) do
		local slot = parchment(new("TextButton", { Size = UDim2.fromOffset(70, 70), Text = "", AutoButtonColor = false }, spellbar))
		local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = s.color, BorderSizePixel = 0 }, slot)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		new("TextLabel", { Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = BODY, TextSize = 11, TextColor3 = INK, Text = s.name }, slot)
		new("TextLabel", { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Font = BODY, TextSize = 11, TextColor3 = EDGE, Text = tostring(i) }, slot)
		local cd = new("Frame", { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = C(20, 14, 10), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 4 }, slot)
		local lock = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(30, 24, 20), BackgroundTransparency = 0.25, Font = BODY, TextSize = 12, TextColor3 = C(230, 220, 200), Text = "Level " .. s.level, ZIndex = 5 }, slot)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, lock)
		HUD.slots[i] = { button = slot, cd = cd, lock = lock, stroke = slot:FindFirstChildOfClass("UIStroke") }
	end

	-- top right: what to do next
	local obj = parchment(new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 56), Size = UDim2.fromOffset(280, 62) }, gui))
	HUD.chapter = new("TextLabel", { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), BackgroundTransparency = 1, Font = TITLE, TextSize = 18, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left }, obj)
	HUD.objective = new("TextLabel", { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 26), BackgroundTransparency = 1, Font = BODY, TextSize = 13, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, obj)

	-- middle: big banners; left: a running feed of small things
	HUD.banner = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromOffset(600, 50), BackgroundTransparency = 1, Font = TITLE, TextSize = 40, TextColor3 = C(255, 233, 168), TextStrokeTransparency = 0.3, TextTransparency = 1, TextStrokeColor3 = C(40, 24, 10) }, gui)
	HUD.banner2 = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(600, 30), BackgroundTransparency = 1, Font = BODY, TextSize = 20, TextColor3 = C(255, 240, 210), TextStrokeTransparency = 0.4, TextTransparency = 1 }, gui)
	HUD.feed = new("Frame", { Position = UDim2.new(0, 16, 1, -260), Size = UDim2.fromOffset(380, 150), BackgroundTransparency = 1 }, gui)
	new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 2) }, HUD.feed)

	-- fades and cutscenes
	HUD.black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(4, 5, 8), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, gui)
	HUD.barTop = new("Frame", { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, -0.12), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, ZIndex = 18 }, gui)
	HUD.barBottom = new("Frame", { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 1), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, ZIndex = 18 }, gui)
	HUD.subtitle = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.94), Size = UDim2.new(0.8, 0, 0, 40), BackgroundTransparency = 1, Font = BODY, TextSize = 22, TextColor3 = C(242, 230, 202), TextTransparency = 1, TextWrapped = true, ZIndex = 21 }, gui)
	HUD.skip = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 14), Size = UDim2.fromOffset(200, 20), BackgroundTransparency = 1, Font = BODY, TextSize = 13, TextColor3 = C(200, 190, 170), Text = "Click or press Space to skip", Visible = false, ZIndex = 21 }, gui)

	-- Pip's tips
	local pip = parchment(new("Frame", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(16, 56), Size = UDim2.fromOffset(320, 104), Visible = false }, gui))
	new("TextLabel", { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(100, 18), BackgroundTransparency = 1, Font = TITLE, TextSize = 16, TextColor3 = RED, Text = "Pip", TextXAlignment = Enum.TextXAlignment.Left }, pip)
	HUD.pipText = new("TextLabel", { Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 0, 44), BackgroundTransparency = 1, Font = BODY, TextSize = 14, TextColor3 = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, pip)
	HUD.pipNext = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.fromOffset(70, 24), BackgroundColor3 = C(58, 38, 24), Font = BODY, TextSize = 13, TextColor3 = PARCH, Text = "Next" }, pip)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, HUD.pipNext)
	HUD.pipSkip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -86, 1, -8), Size = UDim2.fromOffset(80, 24), BackgroundColor3 = C(58, 38, 24), Font = BODY, TextSize = 13, TextColor3 = PARCH, Text = "Skip tips" }, pip)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, HUD.pipSkip)
	HUD.pip = pip
	return gui
end

function HUD.setSelected(i)
	for k, s in ipairs(HUD.slots) do
		s.stroke.Color = k == i and C(220, 160, 40) or EDGE
		s.stroke.Thickness = k == i and 3 or 1.5
	end
end

function HUD.message(text, color)
	local l = new("TextLabel", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = BODY, TextSize = 15, TextColor3 = color or C(255, 240, 220), TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Left, Text = text }, HUD.feed)
	task.delay(4, function()
		TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(1)
		l:Destroy()
	end)
end

function HUD.showBanner(label, text, color)
	label.Text = text
	label.TextColor3 = color or label.TextColor3
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.3
	task.delay(2.6, function()
		if label.Text == text then
			TweenService:Create(label, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function HUD.fade(to, t)
	local tw = TweenService:Create(HUD.black, TweenInfo.new(t or 0.6), { BackgroundTransparency = to and 0 or 1 })
	tw:Play()
	return tw
end

function HUD.letterbox(on)
	TweenService:Create(HUD.barTop, TweenInfo.new(0.6), { Position = UDim2.fromScale(0, on and 0 or -0.12) }):Play()
	TweenService:Create(HUD.barBottom, TweenInfo.new(0.6), { Position = UDim2.fromScale(0, on and 0.88 or 1) }):Play()
	HUD.skip.Visible = on
end

function HUD.say(text)
	HUD.subtitle.Text = text
	HUD.subtitle.TextTransparency = 1
	TweenService:Create(HUD.subtitle, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
end

function HUD.setObjective(chapter)
	local c = Config.Story[chapter] or Config.Story[#Config.Story]
	HUD.chapter.Text = c.title
	local text = c.objective
	if c.id == "wards" then
		local mask, n = player:GetAttribute("Wards") or 0, 0
		for k = 0, 2 do
			if math.floor(mask / 2 ^ k) % 2 == 1 then
				n = n + 1
			end
		end
		text = text .. " (" .. n .. "/3)"
	end
	HUD.objective.Text = text
end

return HUD
