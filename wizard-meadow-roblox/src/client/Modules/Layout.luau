-- Keep the reticle centered at physical viewport size. Scale the surrounding groups separately.
local UIS = game:GetService("UserInputService")
local Layout = {}
function Layout.start(HUD, minimap, Movement, Trials)
	local new, C = HUD.new, Color3.fromRGB
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local groups = {}
	local function size(frame, scale)
		if not groups[frame] then
			groups[frame] = new("UIScale", {}, frame)
		end
		groups[frame].Scale = scale
	end
	local function action(title, x, y, callback)
		local b = new("TextButton", { Text = title, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, x, 1, y),
			Size = UDim2.fromOffset(62, 46), BackgroundColor3 = C(14, 41, 54), BackgroundTransparency = 0.12, Font = Enum.Font.GothamBold,
			TextSize = 14, TextColor3 = C(255, 233, 173), Visible = touch, BorderSizePixel = 0 }, HUD.play)
		new("UICorner", { CornerRadius = UDim.new(0, 15) }, b)
		new("UIStroke", { Color = C(227, 178, 93), Thickness = 1.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		b.Activated:Connect(function() callback(b) end)
	end
	action("Roll", -91, -100, Trials.dodge)
	action("Flask", -20, -155, Trials.drink)
	action("Run", -162, -100, function(b)
		Movement.sprint = not Movement.sprint
		b.Text = Movement.sprint and "Walk" or "Run"
	end)
	HUD.flaskKey.Visible = not touch
	HUD.cursorHint.Visible = not touch
	local function fit()
		local v = workspace.CurrentCamera.ViewportSize
		local w, h = math.max(300, v.X), math.max(280, v.Y)
		local compact = w < 1000 or h < 590 or touch
		local narrow = w < 620
		local s = math.clamp(math.min(w / 1250, h / 725), 0.66, 1.23)
		local mini = math.min(s, w / 620)
		local bar = math.min(1.14, w / (narrow and 725 or 1060), h / 526)
		size(HUD.stats, math.min(s, w / 592))
		size(HUD.spellRow, math.clamp(w / 1100, 0.7, 1.18))
		size(HUD.spellName, s)
		size(HUD.studying, s)
		size(HUD.tools, math.min(s, w / 450))
		size(HUD.pip, math.min(s, w / 640))
		size(minimap, mini)
		size(HUD.tracker, math.min(s, w / 562))
		size(HUD.feed, math.min(s, w / 688))
		size(HUD.foe, math.min(bar, w / 740))
		size(HUD.xpRow, math.min(s, w / (compact and 985 or 1320)))
		for _, l in ipairs({ HUD.title, HUD.banner, HUD.banner2 }) do
			size(l, math.min(w / 775, h / 692, 1.2))
		end
		local messageScale = math.clamp(math.min(w / 820, h / 670), 0.49, 1.12)
		size(HUD.moment.band, messageScale)
		HUD.moment.band.Size = UDim2.new(1 / messageScale, 0, 0, 110)
		HUD.moment.sub.TextWrapped = true
		HUD.banner.Position = UDim2.fromScale(0.5, 0.275)
		HUD.banner2.Position = UDim2.fromScale(0.5, 0.36)
		HUD.banner2.Size = UDim2.fromOffset(compact and 478 or 600, 54)
		HUD.subtitle.TextSize = math.clamp(math.floor(h / 36), 13, 23)
		HUD.subtitle.Size = UDim2.new(0.92, 0, 0, math.max(48, h * 0.1))
		local top = narrow and 60 or 12
		local rowSize = groups[HUD.spellRow].Scale
		HUD.spellRow.Position = UDim2.new(0.5, 0, 0, top)
		HUD.spellName.Position = UDim2.new(0.5, 0, 0, top + 63 * rowSize)
		HUD.studying.Position = UDim2.new(0.5, 0, 0, top + 86 * rowSize)
		minimap.Position = UDim2.new(1, -14, 0, 14)
		HUD.tracker.Position = UDim2.new(1, -14, 0, 26 + 160 * mini)
		HUD.pip.Position = UDim2.fromOffset(14, narrow and 143 or 65)
		HUD.stats.Position = UDim2.new(0, 10, 1, -(compact and 76 or 80 * s + 14))
		HUD.tools.Position = UDim2.new(1, touch and -108 or -12, 1, compact and -32 or -14)
		HUD.cursorHint.Position = UDim2.new(1, -14, 1, -(groups[HUD.tools].Scale * 62 + (compact and 38 or 20)))
		HUD.xpRow.Position = UDim2.new(0.5, 0, 1, compact and -4 or -16)
		HUD.foe.Position = UDim2.new(0.5, 0, 1, compact and -84 or -78)
		HUD.feed.Position = UDim2.new(0, 16, 1, -(compact and 190 or 258 * s))
		if narrow then
			HUD.tools.Position = UDim2.new(1, -8, 1, -254)
			HUD.pip.Position = UDim2.fromOffset(10, 209)
		end
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end
return Layout
