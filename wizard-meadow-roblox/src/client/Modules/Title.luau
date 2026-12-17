-- The tower stays in view on the right while the player chooses a wizard.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Perf = require(script.Parent.Perf)
local Title = {}
local player = Players.LocalPlayer
local C = Color3.fromRGB
local gold, warm, cream, mint, night = C(234, 187, 100), C(255, 221, 148), C(255, 249, 225), C(143, 230, 204), C(10, 24, 34)
local display, sans = Enum.Font.Fantasy, Enum.Font.GothamMedium

function Title.show(HUD, onStart)
	local camera = workspace.CurrentCamera
	local oldFOV = camera.FieldOfView
	local new = HUD.new
	HUD.play.Visible = false
	local root = new("Frame", { Name = "Title", Size = UDim2.fromScale(1, 1), BackgroundColor3 = night, BorderSizePixel = 0, ZIndex = 30 }, HUD.gui)
	new("UIGradient", { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.015), NumberSequenceKeypoint.new(0.28, 0.12),
		NumberSequenceKeypoint.new(0.64, 0.86), NumberSequenceKeypoint.new(1, 0.96)
	}) }, root)
	local edge = new("Frame", { Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.7), BackgroundColor3 = night, BorderSizePixel = 0 }, root)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.24) }, edge)
	local panel = new("Frame", { Position = UDim2.fromScale(0.072, 0.52), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(398, 484), BackgroundTransparency = 1, ZIndex = 3 }, root)
	local scale = new("UIScale", {}, panel)
	local function label(parent, content, x, y, width, height, size, font, color)
		return new("TextLabel", { BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), Text = content, TextColor3 = color,
			TextSize = size, Font = font, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 }, parent)
	end
	local function diamond(parent, x, y, size, color)
		return new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(size, size), Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 4 }, parent)
	end
	local function rule(x, y, w)
		new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 1), BackgroundColor3 = gold, BackgroundTransparency = 0.35, BorderSizePixel = 0 }, panel)
	end
	local sigil = diamond(panel, 17, 22, 22, night)
	new("UIStroke", { Color = gold, Thickness = 1.5 }, sigil)
	local dial = diamond(panel, 17, 22, 16, night)
	new("UIStroke", { Color = mint, Thickness = 1 }, dial)
	diamond(panel, 17, 22, 7, warm)
	label(panel, "S T A R F A L L    /    M E A D O W V A L E", 48, 6, 350, 32, 12, Enum.Font.GothamBold, mint)
	local first = label(panel, "Wizard", 0, 42, 398, 90, 85, display, cream)
	local second = label(panel, "Meadow", 0, 115, 398, 94, 85, display, warm)
	for _, title in ipairs({ first, second }) do
		new("UIStroke", { Color = C(6, 20, 27), Thickness = 1.8, Transparency = 0.38 }, title)
	end
	rule(0, 225, 155)
	diamond(panel, 168, 225, 8, gold)
	rule(181, 225, 155)

	local actions = new("Frame", { Size = UDim2.fromOffset(356, 218), Position = UDim2.fromOffset(0, 250), BackgroundTransparency = 1 }, panel)
	local function button(holder, title, sub, x, y, width, primary)
		local color = primary and warm or C(20, 43, 54)
		local h = sub and 66 or 50
		local b = new("TextButton", { Name = title, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, h), Text = "",
			BackgroundColor3 = color, BackgroundTransparency = primary and 0 or 0.09, AutoButtonColor = false, Modal = true, BorderSizePixel = 0 }, holder)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1.4, Color = primary and cream or C(115, 155, 155), Transparency = 0.26 }, b)
		local l = label(b, title, 18, sub and 5 or 0, width - 32, sub and 31 or h, sub and 25 or 16, sub and display or sans, primary and night or cream)
		local detail
		if sub then
			detail = label(b, sub, 18, 34, width - 42, 22, 13, sans, primary and C(63, 54, 41) or C(186, 210, 208))
			label(b, "›", width - 28, 0, 26, h, 30, sans, primary and night or gold)
		end
		local function tint(on)
			TweenService:Create(b, TweenInfo.new(0.16), { BackgroundColor3 = on and (primary and cream or C(39, 80, 84)) or color }):Play()
		end
		b.MouseEnter:Connect(function() tint(true) end)
		b.MouseLeave:Connect(function() tint(false) end)
		return b, l, detail
	end
	local status = player:GetAttribute("SaveStatus")
	local hasSave = player:GetAttribute("HasSave") or player:GetAttribute("SeenIntro") or (player:GetAttribute("Level") or 1) > 1
	local lv = player:GetAttribute("Level") or 1
	local chapter = Config.Story[player:GetAttribute("Chapter") or 1] or Config.Story[1]
	local primary = button(actions, hasSave and "Continue" or "New game",
		hasSave and ("Level " .. lv .. "   /   " .. chapter.title .. "   /   " .. player.leaderstats.Gold.Value .. " gold") or "Light the lanterns with Pip", 0, 0, 336, true)
	local help = button(actions, "Controls", nil, 0, 79, 160)
	local graphics, quality = button(actions, "Graphics", nil, 174, 79, 162)
	local reset
	if hasSave then
		reset = button(actions, "New game", nil, 0, 142, 336)
	end
	local statusLabel = label(panel, "", 0, hasSave and 449 or 392, 390, 32, 13, sans, C(202, 220, 211))
	statusLabel.Text = status == "Offline" and "Save unavailable. Progress is temporary." or status == "Session" and "Local play  /  Progress lasts for this session" or "Progress saves automatically"
	if not hasSave then
		label(panel, "At level 3, call the comet griffin", 0, 417, 388, 28, 15, sans, warm)
		label(panel, "Play solo or earn your wings together.", 0, 442, 388, 26, 13, sans, mint)
	end
	local modal = new("Frame", { BackgroundColor3 = night, BackgroundTransparency = 0, Size = UDim2.fromOffset(384, 430),
		Position = UDim2.fromOffset(-12, 43), ZIndex = 12, Visible = false }, panel)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, modal)
	new("UIStroke", { Color = gold, Thickness = 1.5 }, modal)
	local heading = label(modal, "Controls", 24, 16, 340, 48, 34, display, warm)
	local rows = {}
	for i = 1, 7 do
		rows[i] = label(modal, "", 24, 39 + i * 35, 342, 32, 15, sans, cream)
	end
	local back = button(modal, "Back", nil, 22, 324, 144, true)
	local erase = button(modal, "Start over", nil, 182, 324, 178)
	local function selectButton(b)
		if UIS.GamepadEnabled and not UIS.KeyboardEnabled then
			GuiService.SelectedObject = b
		end
	end
	local function show(mode)
		modal.Visible = mode ~= nil
		actions.Visible = not modal.Visible
		statusLabel.Visible = not modal.Visible
		first.Visible, second.Visible = not modal.Visible, not modal.Visible
		erase.Visible = mode == "reset"
		local lines
		if mode == "reset" then
			heading.Text = "Start over?"
			lines = { "Your level " .. lv .. " wizard will be replaced.", "This clears spells, gold, quests and", "your saved journey through the realms.", "", "Choose Back to keep this wizard." }
		else
			heading.Text = "Controls"
			if UIS.TouchEnabled and not UIS.KeyboardEnabled then
				lines = { "Drag to look. Use the stick to move.", "Tap the world to cast there.", "Tap a spell at the top to select it.", "Tap Roll or Flask during battle.", "Hold the red prompt to interact.", "Open Book, Bag or Map with a tap.", "Use + and – to zoom the map." }
			elseif UIS.GamepadEnabled and not UIS.KeyboardEnabled then
				lines = { "Left stick  /  Move  ·  Press to run", "Right stick  /  Look       A  /  Jump", "RT  /  Cast      X  /  Interact", "D-pad left or right  /  Select spell", "B  /  Roll      D-pad up  /  Flask", "Y  /  Grimoire      Select  /  Map", "A  /  Skip a story scene" }
			else
				lines = { "WASD  /  Move     Shift  /  Run", "Space  /  Jump      E  /  Interact", "Hold click  /  Cast at the crosshair", "1–5, Q or scroll  /  Switch spells", "C  /  Roll     R  /  Flask     H  /  Potion", "K  /  Book     B  /  Bag     M  /  Map", "Left Alt  /  Cursor     P  /  Graphics" }
			end
		end
		for i, line in ipairs(rows) do
			line.Text = lines[i] or ""
		end
		selectButton(mode and back or primary)
	end
	local startTime, done = os.clock(), false
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 54
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - startTime
		local vs = camera.ViewportSize
		local narrow = vs.X < vs.Y * 1.15
		scale.Scale = math.min(1.32, (vs.Y - 52) / 502, vs.X / (narrow and 462 or 920))
		panel.Position = UDim2.fromScale(narrow and 0.09 or 0.072, 0.53)
		quality.Text = Perf.low and "Detail · Low" or "Detail · High"
		dial.Rotation = t * 18
		local a = 1.1 + math.sin(t * 0.045) * 0.45
		local aim = Config.Places.tower + Vector3.new(0, 34, 0)
		local from = Config.Places.tower + Vector3.new(math.cos(a) * 143, 32 + math.sin(t * 0.16) * 4, math.sin(a) * 143)
		local view = CFrame.lookAt(from, aim)
		camera.CFrame = view * CFrame.Angles(0, narrow and 0.12 or 0.29, 0)
		camera.Focus = CFrame.new(aim)
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
	end)
	local function go(fresh)
		if done then return end
		done = true
		HUD.fade(true, 0.42).Completed:Wait()
		conn:Disconnect()
		root:Destroy()
		camera.FieldOfView = oldFOV
		camera.CameraType = Enum.CameraType.Custom
		HUD.play.Visible = true
		HUD.fade(false, 0.6)
		onStart(fresh)
	end
	primary.Activated:Connect(function() go(not hasSave) end)
	help.Activated:Connect(function() show("help") end)
	graphics.Activated:Connect(function() Perf.set(not Perf.low, true) end)
	back.Activated:Connect(function() show(nil) end)
	erase.Activated:Connect(function() if erase.Visible and modal.Visible then go(true) end end)
	if reset then
		reset.Activated:Connect(function() show("reset") end)
	end
	selectButton(primary)
end
return Title
