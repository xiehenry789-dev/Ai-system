-- Your side of the hard road (server: Rest and Ruins): the dodge roll (C, Left Ctrl or B on a
-- gamepad) with its stamina bar, the flask (R or D-pad up) and its count, the great foe's bar
-- along the bottom of the screen, and the big moments written across it: resting, falling,
-- a foe's name as you step through the mist, its rage at half health, and its fall.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trials = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local Act = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Act")
local DODGE_COST = 24

local rollUntil, rollDir, rollT = 0, Vector3.zero, 0

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function text(props, parent)
	props.BackgroundTransparency = 1
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.4
	props.TextStrokeColor3 = props.TextStrokeColor3 or C(10, 6, 4)
	return new("TextLabel", props, parent)
end

-- words across the middle of the screen that swell in and fade away
local big
local function moment(main, sub, color, hold)
	if not big then
		return
	end
	big.band.Visible = true
	big.main.Text = main
	big.main.TextColor3 = color
	big.sub.Text = sub or ""
	for _, o in ipairs({ big.main, big.sub }) do
		o.TextTransparency = 1
		o.TextStrokeTransparency = 1
		TweenService:Create(o, TweenInfo.new(0.9), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
	end
	big.band.BackgroundTransparency = 1
	TweenService:Create(big.band, TweenInfo.new(0.9), { BackgroundTransparency = 0.45 }):Play()
	big.main.TextSize = 40
	TweenService:Create(big.main, TweenInfo.new(hold + 1, Enum.EasingStyle.Sine), { TextSize = 50 }):Play()
	local token = {}
	big.token = token
	task.delay(hold, function()
		if big.token ~= token then
			return
		end
		for _, o in ipairs({ big.main, big.sub }) do
			TweenService:Create(o, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		TweenService:Create(big.band, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	end)
end

function Trials.start(HUD, Movement, canAct)
	local play = HUD.play
	-- stamina: a thin green bar right under your health
	local stats = HUD.hp.Parent.Parent
	local stBg = new("Frame", { Position = UDim2.fromOffset(34, 31), Size = UDim2.fromOffset(220, 8), BackgroundColor3 = C(14, 22, 12), BorderSizePixel = 0 }, stats)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, stBg)
	new("UIStroke", { Color = C(8, 12, 6), Thickness = 1.5 }, stBg)
	local st = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(110, 200, 90), BorderSizePixel = 0 }, stBg)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, st)
	new("UIGradient", { Color = ColorSequence.new(C(170, 240, 130), C(70, 150, 50)), Rotation = 90 }, st)
	HUD.gold.Position = UDim2.fromOffset(34, 44)
	HUD.potions.Position = UDim2.fromOffset(153, 44)
	HUD.potions.Size = UDim2.fromOffset(107, 20)
	-- the flask: a little bottle by the bars with how many you have left
	local flask = new("TextButton", { Text = "", Position = UDim2.fromOffset(262, 30), Size = UDim2.fromOffset(58, 34), BackgroundColor3 = C(40, 22, 14), BorderSizePixel = 0 }, stats)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, flask)
	new("UIStroke", { Color = C(200, 150, 80), Thickness = 1.5 }, flask)
	local bottle = text({ Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(26, 34), Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = C(255, 150, 90), Text = "⚱" }, flask)
	local count = text({ Position = UDim2.fromOffset(26, 0), Size = UDim2.fromOffset(30, 34), Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = C(255, 236, 200), Text = "3" }, flask)
	local key = new("TextLabel", { Position = UDim2.fromOffset(-6, -8), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = C(20, 14, 10), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C(235, 196, 110), Text = "R" }, flask)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, key)

	-- the great foe's bar, wide along the bottom
	local foe = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -70), Size = UDim2.fromOffset(640, 44), BackgroundTransparency = 1, Visible = false }, play)
	HUD.foe = foe
	HUD.flask = flask
	HUD.flaskKey = key
	local foeName = text({ Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.Fantasy, TextSize = 20, TextColor3 = C(242, 232, 210), TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, foe)
	local foeBg = new("Frame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = C(20, 8, 6), BorderSizePixel = 0 }, foe)
	new("UIStroke", { Color = C(150, 120, 70), Thickness = 1.5 }, foeBg)
	local foeLag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(240, 200, 120), BorderSizePixel = 0 }, foeBg)
	local foeHp = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(170, 30, 24), BorderSizePixel = 0, ZIndex = 2 }, foeBg)
	new("UIGradient", { Color = ColorSequence.new(C(210, 50, 40), C(120, 14, 10)), Rotation = 90 }, foeHp)

	-- the big words
	local band = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 20 }, HUD.gui)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) }) }, band)
	big = {
		band = band,
		main = text({ Size = UDim2.new(1, 0, 0, 70), Font = Enum.Font.Fantasy, TextSize = 46, TextColor3 = C(255, 255, 255), Text = "", TextTransparency = 1, ZIndex = 21 }, band),
		sub = text({ Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.Merriweather, TextSize = 18, TextColor3 = C(230, 220, 200), Text = "", TextTransparency = 1, ZIndex = 21 }, band),
	}

	HUD.moment = big
	local shownHp = 1
	RunService.RenderStepped:Connect(function(dt)
		local s = (player:GetAttribute("Stamina") or 100) / 100
		st.Size = UDim2.fromScale(math.clamp(s, 0, 1), 1)
		st.BackgroundTransparency = s >= 1 and 0.35 or 0
		local n = player:GetAttribute("Flasks") or 0
		count.Text = tostring(n)
		bottle.TextColor3 = n > 0 and C(255, 150, 90) or C(120, 110, 100)
		local star = player:GetAttribute("InStarfall") and (ReplicatedStorage:GetAttribute("StarPhase") or 0) > 0
		local name = star and ("Aster   /   " .. (ReplicatedStorage:GetAttribute("StarTime") or 0) .. "s") or player:GetAttribute("FoeName")
		foe.Visible = name ~= nil
		if name then
			foeName.Text = name
			if star then
				local hint = ReplicatedStorage:GetAttribute("StarHint")
				foeName.Text = name .. "     " .. (hint or "Frost + Fire")
				foeName.TextColor3 = hint and (string.find(hint, "cyan") and C(112,255,244) or C(255,165,144)) or C(255,230,159)
				foeName.TextXAlignment = Enum.TextXAlignment.Center
			else
				foeName.TextColor3 = C(242,232,210)
				foeName.TextXAlignment = Enum.TextXAlignment.Left
			end
			local hp = star and (ReplicatedStorage:GetAttribute("StarHP") or 1000) / 1000 or math.clamp(player:GetAttribute("FoeHP") or 1, 0, 1)
			foeHp.Size = UDim2.fromScale(hp, 1)
			shownHp = shownHp + (hp - shownHp) * math.min(1, dt * 2.5)
			if shownHp < hp then
				shownHp = hp
			end
			foeLag.Size = UDim2.fromScale(shownHp, 1)
		else
			shownHp = 1
		end
	end)

	-- ── the roll ──
	local function dodge()
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 or os.clock() < rollUntil + 0.15 then
			return
		end
		if (player:GetAttribute("Stamina") or 100) < DODGE_COST then
			Movement.shake(0.1)
			return
		end
		local dir = hum.MoveDirection * Vector3.new(1, 0, 1)
		if dir.Magnitude < 0.1 then
			-- standing still: a quick hop backwards
			dir = -camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		end
		if dir.Magnitude < 0.01 then
			return
		end
		rollDir = dir.Unit
		rollT = 0
		rollUntil = os.clock() + 0.38
		Act:FireServer("dodge")
	end
	local function drink()
		if (player:GetAttribute("Flasks") or 0) <= 0 then
			moment("", "Your flasks are empty", C(255, 255, 255), 1.2)
		end
		Act:FireServer("flask")
	end
	flask.Activated:Connect(function()
		if canAct() then drink() end
	end)
	Trials.dodge = function() if canAct() then dodge() end end
	Trials.drink = function() if canAct() then drink() end end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not canAct() then
			return
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.C or k == Enum.KeyCode.LeftControl or k == Enum.KeyCode.ButtonB then
			dodge()
		elseif k == Enum.KeyCode.R or k == Enum.KeyCode.DPadUp then
			drink()
		end
	end)
	-- while rolling: carried along fast, the view dipping and tilting into the roll
	local applied = CFrame.new()
	RunService:BindToRenderStep("WizardRollUndo", Enum.RenderPriority.Camera.Value - 2, function()
		camera.CFrame = camera.CFrame * applied:Inverse()
		applied = CFrame.new()
	end)
	RunService:BindToRenderStep("WizardRoll", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local now = os.clock()
		if now > rollUntil then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		rollT = rollT + dt
		local t = math.clamp(rollT / 0.38, 0, 1)
		local speed = 62 * (1 - t * 0.6)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(rollDir.X * speed, math.min(v.Y, 6), rollDir.Z * speed)
		if camera.CameraType == Enum.CameraType.Custom then
			local side = camera.CFrame.RightVector:Dot(rollDir)
			local dip = math.sin(t * math.pi)
			applied = CFrame.new(0, -dip * 1.6, 0) * CFrame.Angles(-dip * 0.12, 0, -side * dip * 0.22)
			camera.CFrame = camera.CFrame * applied
		end
	end)

	-- ── the big moments ──
	Act.OnClientEvent:Connect(function(kind, a, b)
		if kind == "rest" then
			moment("RESTED", tostring(a or ""), C(255, 222, 150), 2.2)
		elseif kind == "fallen" then
			local gold = tonumber(a) or 0
			moment("YOU HAVE FALLEN", gold > 0 and ("Your " .. gold .. " gold lies where you fell. Reach it before you fall again.") or "", C(200, 40, 30), 3.2)
		elseif kind == "foe" then
			moment(tostring(a or ""), tostring(b or ""), C(242, 232, 210), 3)
			Movement.shake(0.6)
		elseif kind == "phase" then
			moment("", tostring(a or "") .. " is enraged", C(255, 120, 90), 2)
			Movement.shake(1.2)
		elseif kind == "felled" then
			moment("LEGEND FELLED", tostring(a or ""), C(255, 214, 120), 4)
		end
	end)
end

function Trials.rolling()
	return os.clock() < rollUntil
end

return Trials
