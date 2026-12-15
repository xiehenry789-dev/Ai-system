-- The screen, laid out like the original game: Pip's tips top left, the spell row top centre,
-- the minimap and quest tracker top right, level and health bottom left, a crosshair, the red
-- "[E] ..." prompt, banners, a message feed, fades and cutscene letterboxing.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Book = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Spellbook"))

local HUD = {}
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PARCH, INK, EDGE, RED, GOLD = C(242, 230, 202), C(42, 26, 12), C(122, 90, 54), C(150, 44, 30), C(235, 196, 110)
local BODY, TITLE = Enum.Font.Merriweather, Enum.Font.Fantasy

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
HUD.new = new

local function parchment(frame)
	frame.BackgroundColor3 = PARCH
	frame.BorderSizePixel = 0
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, frame)
	new("UIStroke", { Color = EDGE, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	new("UIGradient", { Color = ColorSequence.new(C(250, 240, 216), C(228, 212, 178)), Rotation = 90 }, frame)
	return frame
end
HUD.parchment = parchment

local function shadowText(props, parent)
	props.BackgroundTransparency = 1
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.55
	props.TextStrokeColor3 = props.TextStrokeColor3 or C(20, 12, 6)
	return new("TextLabel", props, parent)
end

function HUD.build()
	local gui = new("ScreenGui", { Name = "WizardHUD", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	HUD.gui = gui
	local play = new("Frame", { Name = "Play", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	HUD.play = play
	play.Visible = false

	-- bottom left: health, a big clear bar; gold and potions under it
	local stats = new("Frame", { Position = UDim2.new(0, 18, 1, -96), Size = UDim2.fromOffset(320, 80), BackgroundTransparency = 1 }, play)
	shadowText({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(30, 30), Font = Enum.Font.GothamBold, TextSize = 24, TextColor3 = C(255, 90, 80), Text = "♥" }, stats)
	local hpBg = new("Frame", { Position = UDim2.fromOffset(34, 2), Size = UDim2.fromOffset(286, 26), BackgroundColor3 = C(34, 12, 10), BorderSizePixel = 0 }, stats)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, hpBg)
	new("UIStroke", { Color = C(14, 6, 4), Thickness = 2 }, hpBg)
	HUD.hpLag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(255, 210, 160), BorderSizePixel = 0 }, hpBg)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, HUD.hpLag)
	HUD.hp = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(190, 44, 34), BorderSizePixel = 0, ZIndex = 2 }, hpBg)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, HUD.hp)
	new("UIGradient", { Color = ColorSequence.new(C(240, 96, 70), C(150, 26, 20)), Rotation = 90 }, HUD.hp)
	HUD.hpText = shadowText({ Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C(255, 246, 230), ZIndex = 3, Text = "100 / 100" }, hpBg)
	HUD.gold = shadowText({ Position = UDim2.fromOffset(34, 34), Size = UDim2.fromOffset(140, 20), Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "● 0" }, stats)
	HUD.potions = shadowText({ Position = UDim2.fromOffset(150, 34), Size = UDim2.fromOffset(170, 20), Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C(255, 170, 170), TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, stats)

	-- bottom centre: experience, a long bar with your level in a badge, and what you need for the next
	local xpRow = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(560, 40), BackgroundTransparency = 1 }, play)
	HUD.xpRow, HUD.stats = xpRow, stats
	local xpBg = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0), Size = UDim2.new(1, -40, 0, 16), BackgroundColor3 = C(26, 18, 12), BorderSizePixel = 0 }, xpRow)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, xpBg)
	new("UIStroke", { Color = C(14, 8, 4), Thickness = 2 }, xpBg)
	HUD.xp = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, xpBg)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, HUD.xp)
	new("UIGradient", { Color = ColorSequence.new(C(255, 232, 150), C(214, 150, 40)), Rotation = 90 }, HUD.xp)
	HUD.xpText = shadowText({ Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C(255, 248, 230), ZIndex = 3, Text = "0 / 40 XP" }, xpBg)
	local badge = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C(120, 36, 24), BorderSizePixel = 0, ZIndex = 4 }, xpRow)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
	new("UIStroke", { Color = GOLD, Thickness = 3 }, badge)
	HUD.levelBadge = badge
	HUD.level = shadowText({ Size = UDim2.fromScale(1, 1), Font = TITLE, TextSize = 22, TextColor3 = C(255, 240, 210), Text = "1", ZIndex = 5 }, badge)
	HUD.xpPop = shadowText({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(200, 22), Font = Enum.Font.GothamBold, TextSize = 17, TextColor3 = GOLD, TextTransparency = 1, TextStrokeTransparency = 1, Text = "" }, xpRow)

	-- bottom right: your Grimoire, your bag and the map, to click (hold Left Alt for the cursor) or by key
	local menu = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -16), Size = UDim2.fromOffset(3 * 70, 78), BackgroundTransparency = 1 }, play)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right }, menu)
	HUD.menu = {}
	HUD.tools = menu
	for _, m in ipairs({ { "book", "K", "Book", "K" }, { "bag", "B", "Bag", "B" }, { "map", "M", "Map", "M" } }) do
		local b = new("TextButton", { Size = UDim2.fromOffset(62, 62), BackgroundColor3 = C(16, 37, 47), BackgroundTransparency = 0.09, AutoButtonColor = true, Text = "", LayoutOrder = #HUD.menu + 1 }, menu)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
		new("UIStroke", { Color = GOLD, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1.4 }, b)
		new("TextLabel", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Font = TITLE, TextColor3 = GOLD, TextSize = 28, Text = m[2] }, b)
		shadowText({ Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 16), Font = BODY, TextSize = 12, TextColor3 = PARCH, Text = m[3] }, b)
		HUD.menu[m[1]] = b
		HUD.menu[#HUD.menu + 1] = b
	end
	HUD.cursorHint = shadowText({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -96), Size = UDim2.fromOffset(240, 16), Font = BODY, TextSize = 12, TextColor3 = C(220, 210, 190), TextXAlignment = Enum.TextXAlignment.Right, Text = "Hold Left Alt to click" }, play)

	-- top centre: the spells, the chosen one larger
	local row = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(5 * 64, 70), BackgroundTransparency = 1 }, play)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Top }, row)
	HUD.slots = {}
	HUD.spellRow = row
	for i = 1, 5 do
		local slot = new("TextButton", { Size = UDim2.fromOffset(52, 52), Text = "", AutoButtonColor = false, BackgroundColor3 = C(16, 37, 47), BorderSizePixel = 0 }, row)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, slot)
		local stroke = new("UIStroke", { Color = C(150, 110, 60), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, slot)
		local gem = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C(80, 60, 40), BorderSizePixel = 0, Rotation = 45 }, slot)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, gem)
		local grad = new("UIGradient", { Color = ColorSequence.new(C(255, 255, 255), C(80, 60, 40)), Rotation = 135 }, gem)
		local letter = shadowText({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(20, 20), Font = TITLE, TextSize = 14, TextColor3 = C(40, 24, 12), TextStrokeTransparency = 1, Text = "", ZIndex = 3 }, slot)
		shadowText({ Position = UDim2.fromOffset(4, 1), Size = UDim2.fromOffset(12, 14), Font = BODY, TextSize = 11, TextColor3 = PARCH, Text = tostring(i) }, slot)
		local short = shadowText({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -1), Size = UDim2.new(1, -2, 0, 11), Font = BODY, TextSize = 9, TextColor3 = PARCH, Text = "", TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 }, slot)
		local cd = new("Frame", { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = C(10, 6, 4), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 4 }, slot)
		local lock = shadowText({ Size = UDim2.fromScale(1, 1), Font = BODY, TextSize = 20, TextColor3 = C(200, 190, 170), Text = "+", ZIndex = 5, TextWrapped = true }, slot)
		lock.BackgroundTransparency = 0.35
		lock.BackgroundColor3 = C(20, 14, 10)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, lock)
		local seconds = shadowText({ Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = PARCH, Text = "", ZIndex = 6 }, slot)
		HUD.slots[i] = { seconds = seconds, button = slot, cd = cd, lock = lock, stroke = stroke, gem = gem, grad = grad, letter = letter, short = short }
	end
	HUD.studying = shadowText({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(360, 18), Font = BODY, TextSize = 13, TextColor3 = C(235, 196, 110), Text = "" }, play)
	HUD.spellName = shadowText({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(300, 20), Font = TITLE, TextSize = 18, TextColor3 = PARCH, Text = "" }, play)

	-- top right: the quest tracker sits under the minimap
	local tracker = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 196), Size = UDim2.fromOffset(305, 94), BackgroundColor3 = C(11, 28, 40), BackgroundTransparency = 0.18, BorderSizePixel = 0 }, play)
	HUD.tracker = tracker
	new("UICorner", { CornerRadius = UDim.new(0, 9) }, tracker)
	new("UIStroke", { Color = GOLD, Thickness = 1, Transparency = 0.44 }, tracker)
	HUD.chapter = shadowText({ Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, -10, 0, 22), Font = TITLE, TextSize = 20, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right }, tracker)
	HUD.objective = shadowText({ Position = UDim2.fromOffset(10, 29), Size = UDim2.new(1, -20, 0, 36), Font = BODY, TextSize = 14, TextColor3 = PARCH, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = true }, tracker)
	-- the elders' jobs you are on
	HUD.jobs = shadowText({ Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = BODY, TextSize = 13, TextColor3 = C(235, 220, 180), TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Text = "" }, tracker)
	HUD.rift = shadowText({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(300, 22), Font = TITLE, TextSize = 20, TextColor3 = C(200, 150, 255), Text = "" }, play)

	-- the crosshair, and the prompt under it
	local cross = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 1 }, play)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, cross)
	new("UIStroke", { Color = C(255, 250, 240), Thickness = 1.5, Transparency = 0.15 }, cross)
	HUD.cross = cross
	HUD.prompt = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 40), Size = UDim2.fromOffset(240, 36), AutoButtonColor = false, BackgroundColor3 = C(150, 40, 28), Font = TITLE, TextSize = 18, TextColor3 = PARCH, Text = "", Visible = false }, play)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, HUD.prompt)
	new("UIStroke", { Color = C(70, 16, 10), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, HUD.prompt)
	HUD.promptFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C(255, 220, 160), BackgroundTransparency = 0.6, BorderSizePixel = 0 }, HUD.prompt)

	-- banners in the middle, a feed of small things bottom left
	HUD.banner = shadowText({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.fromOffset(700, 56), Font = TITLE, TextSize = 46, TextColor3 = GOLD, TextStrokeTransparency = 0.3, TextTransparency = 1 }, gui)
	HUD.banner2 = shadowText({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.335), Size = UDim2.fromOffset(700, 30), Font = BODY, TextSize = 19, TextColor3 = PARCH, TextTransparency = 1 }, gui)
	HUD.feed = new("Frame", { Position = UDim2.new(0, 18, 1, -270), Size = UDim2.fromOffset(420, 160), BackgroundTransparency = 1 }, play)
	new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 2) }, HUD.feed)

	-- fades and cutscenes
	HUD.black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(4, 5, 8), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 60 }, gui)
	HUD.barTop = new("Frame", { Size = UDim2.new(1, 0, 0.11, 0), Position = UDim2.fromScale(0, -0.11), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, ZIndex = 18 }, gui)
	HUD.barBottom = new("Frame", { Size = UDim2.new(1, 0, 0.11, 0), Position = UDim2.fromScale(0, 1), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, ZIndex = 18 }, gui)
	HUD.title = shadowText({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 60), Font = TITLE, TextSize = 52, TextColor3 = GOLD, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 22 }, gui)
	HUD.subtitle = shadowText({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.945), Size = UDim2.new(0.8, 0, 0, 40), Font = Enum.Font.Merriweather, TextSize = 22, TextColor3 = PARCH, TextTransparency = 1, TextWrapped = true, ZIndex = 21 }, gui)
	HUD.skip = shadowText({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 18), Size = UDim2.fromOffset(240, 20), Font = BODY, TextSize = 13, TextColor3 = C(200, 190, 170), Text = "Click or press Space to skip", Visible = false, ZIndex = 21 }, gui)

	-- Pip's tips, top left
	local pip = parchment(new("Frame", { Position = UDim2.fromOffset(18, 72), Size = UDim2.fromOffset(330, 132), Visible = false }, play))
	new("Frame", { Position = UDim2.fromOffset(12, 13), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C(255, 220, 150), BorderSizePixel = 0 }, pip):SetAttribute("dot", true)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, pip:FindFirstChildOfClass("Frame"))
	new("TextLabel", { Position = UDim2.fromOffset(26, 6), Size = UDim2.fromOffset(100, 22), BackgroundTransparency = 1, Font = TITLE, TextSize = 18, TextColor3 = RED, Text = "Pip", TextXAlignment = Enum.TextXAlignment.Left }, pip)
	HUD.pipCount = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(60, 18), BackgroundTransparency = 1, Font = BODY, TextSize = 12, TextColor3 = EDGE, TextXAlignment = Enum.TextXAlignment.Right }, pip)
	HUD.pipText = new("TextLabel", { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 61), BackgroundTransparency = 1, Font = BODY, TextSize = 15, TextColor3 = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, pip)
	local function btn(text, x)
		local b = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, x, 1, -10), Size = UDim2.fromOffset(text == "Next" and 64 or 90, 26), BackgroundColor3 = C(52, 34, 22), Font = TITLE, TextSize = 15, TextColor3 = PARCH, Text = text, Modal = false }, pip)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
		return b
	end
	HUD.pipSkip = btn("Skip tips", -10)
	HUD.pipNext = btn("Next", -108)
	HUD.pip = pip
	HUD.banner.TextWrapped, HUD.banner2.TextWrapped = true, true
	HUD.banner.TextStrokeTransparency, HUD.banner2.TextStrokeTransparency = 1, 1
	HUD.banner2.Size = UDim2.fromOffset(630, 54)
	return gui
end

function HUD.setSelected(i)
	for k, s in ipairs(HUD.slots) do
		local on = k == i
		s.stroke.Color = on and GOLD or C(150, 110, 60)
		s.stroke.Thickness = on and 3 or 2
		s.button.Size = on and UDim2.fromOffset(60, 60) or UDim2.fromOffset(48, 48)
	end
	local idx = HUD.equip and HUD.equip[i] or 0
	local s = idx > 0 and Book.Spells[idx]
	HUD.spellName.Text = s and s.name or ""
	HUD.spellName.TextColor3 = s and s.color:Lerp(C(255, 255, 255), 0.5) or PARCH
end

-- fill the five slots from what is equipped
function HUD.setEquip(equip)
	HUD.equip = equip
	for k, slot in ipairs(HUD.slots) do
		local idx = equip[k] or 0
		local s = idx > 0 and Book.Spells[idx]
		slot.lock.Visible = not s
		slot.button.BackgroundTransparency = s and 0.08 or 0.52
		slot.gem.Visible = not not s
		slot.short.Visible, slot.letter.Visible = not not s, not not s
		if s then
			local S = Book.Schools[s.school]
			slot.gem.BackgroundColor3 = S.color
			slot.grad.Color = ColorSequence.new(S.color2, S.color)
			slot.letter.Text = string.sub(s.name, 1, 1)
			slot.short.Text = s.name
		end
	end
end

local recent = {}
function HUD.message(text, color)
	if #recent >= 4 then
		local old = table.remove(recent, 1)
		old:Destroy()
	end
	local l = shadowText({ Size = UDim2.new(1, 0, 0, 20), Font = BODY, TextSize = 15, TextColor3 = color or PARCH, TextXAlignment = Enum.TextXAlignment.Left, Text = text }, HUD.feed)
	l.TextWrapped, l.TextSize = true, 14
	l.AutomaticSize = Enum.AutomaticSize.Y
	table.insert(recent, l)
	task.delay(4.5, function()
		if not l.Parent then return end
		TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(1)
		local index = table.find(recent, l)
		if index then
			table.remove(recent, index)
		end
		l:Destroy()
	end)
end

function HUD.showBanner(label, text, color)
	label.Text = text
	if color then
		label.TextColor3 = color
	end
	label.TextTransparency = 1
	TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	task.delay(3, function()
		if label.Text == text then
			TweenService:Create(label, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function HUD.fade(to, t)
	local tw = TweenService:Create(HUD.black, TweenInfo.new(t or 0.6), { BackgroundTransparency = to and 0 or 1 })
	tw:Play()
	return tw
end

function HUD.letterbox(on)
	TweenService:Create(HUD.barTop, TweenInfo.new(0.7), { Position = UDim2.fromScale(0, on and 0 or -0.11) }):Play()
	TweenService:Create(HUD.barBottom, TweenInfo.new(0.7), { Position = UDim2.fromScale(0, on and 0.89 or 1) }):Play()
	HUD.skip.Visible = on
	HUD.play.Visible = not on
end

function HUD.say(text)
	HUD.subtitle.Text = text or ""
	HUD.subtitle.TextTransparency = 1
	TweenService:Create(HUD.subtitle, TweenInfo.new(0.7), { TextTransparency = 0 }):Play()
end

function HUD.bigTitle(text)
	HUD.title.Text = text
	TweenService:Create(HUD.title, TweenInfo.new(1.2), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	task.delay(3, function()
		TweenService:Create(HUD.title, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

function HUD.setObjective(chapter)
	local c = Config.Story[chapter] or Config.Story[#Config.Story]
	HUD.chapter.Text = c.title
	local text = c.objective
	if c.id == "waking" then
		text = text .. " · Level " .. (player:GetAttribute("Level") or 1) .. " / 3"
	elseif c.id == "wards" then
		local function count(mask)
			local n = 0
			for k = 0, 2 do
				if math.floor((mask or 0) / 2 ^ k) % 2 == 1 then
					n = n + 1
				end
			end
			return n
		end
		text = text .. " · freed " .. count(player:GetAttribute("Wardens")) .. "/3 · lit " .. count(player:GetAttribute("Wards")) .. "/3"
	end
	HUD.objective.Text = text
end

return HUD
