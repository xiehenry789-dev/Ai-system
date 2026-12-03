-- The title screen, like the original: "Wizard Meadow" over a slow flight around the tower,
-- with New game and Continue on parchment.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Title = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

function Title.show(HUD, onStart)
	local new, parchment = HUD.new, HUD.parchment
	local gui = HUD.gui
	HUD.play.Visible = false
	local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 30 }, gui)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.45, 0.6), NumberSequenceKeypoint.new(1, 1) }) },
		new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(6, 8, 14), BorderSizePixel = 0, ZIndex = 30 }, root))
	local t1 = new("TextLabel", { Position = UDim2.fromOffset(46, 50), Size = UDim2.fromOffset(500, 70), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 68, TextColor3 = C(246, 236, 214), TextXAlignment = Enum.TextXAlignment.Left, Text = "Wizard", ZIndex = 31 }, root)
	local t2 = new("TextLabel", { Position = UDim2.fromOffset(46, 116), Size = UDim2.fromOffset(500, 70), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 68, TextColor3 = C(232, 190, 100), TextXAlignment = Enum.TextXAlignment.Left, Text = "Meadow", ZIndex = 31 }, root)
	new("UIStroke", { Color = C(30, 18, 8), Thickness = 2 }, t1)
	new("UIStroke", { Color = C(30, 18, 8), Thickness = 2 }, t2)

	local list = new("Frame", { Position = UDim2.fromOffset(46, 210), Size = UDim2.fromOffset(400, 300), BackgroundTransparency = 1, ZIndex = 31 }, root)
	new("UIListLayout", { Padding = UDim.new(0, 12) }, list)
	local hasSave = (player:GetAttribute("Level") or 1) > 1 or (player:GetAttribute("Chapter") or 1) > 1 or player:GetAttribute("SeenIntro")
	local function button(title, sub, primary)
		local b = new("TextButton", { Size = UDim2.fromOffset(400, 70), Text = "", AutoButtonColor = false, Modal = true, ZIndex = 31 }, list)
		if primary then
			b.BackgroundColor3 = C(150, 52, 36)
			new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
			new("UIStroke", { Color = C(80, 24, 14), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		else
			parchment(b)
		end
		local ink = primary and C(250, 236, 214) or C(42, 26, 12)
		new("TextLabel", { Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(360, 26), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 24, TextColor3 = ink, TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 32 }, b)
		new("TextLabel", { Position = UDim2.fromOffset(18, 38), Size = UDim2.fromOffset(360, 20), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, TextSize = 14, TextColor3 = ink, TextTransparency = 0.15, TextXAlignment = Enum.TextXAlignment.Left, Text = sub, ZIndex = 32 }, b)
		b.MouseEnter:Connect(function()
			b.Position = UDim2.fromOffset(6, 0)
		end)
		b.MouseLeave:Connect(function()
			b.Position = UDim2.fromOffset(0, 0)
		end)
		return b
	end
	local level = player:GetAttribute("Level") or 1
	local gold = player:FindFirstChild("leaderstats") and player.leaderstats.Gold.Value or 0
	local cont, fresh
	if hasSave then
		cont = button("Continue", "Level " .. level .. " · " .. gold .. " gold · " .. (Config.Story[player:GetAttribute("Chapter") or 1] or Config.Story[1]).title, true)
		fresh = button("New game", "Start again from level 1", false)
	else
		fresh = button("New game", "Begin as a young wizard in Meadowvale", true)
	end
	local help = button("Controls", "WASD move · click cast · 1-5 spells · K Grimoire · E use", false)

	-- the camera circles the tower slowly while you choose
	camera.CameraType = Enum.CameraType.Scriptable
	local P = Config.Places
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local a = (os.clock() - t0) * 0.05 + 0.8
		local from = P.tower + Vector3.new(math.cos(a) * 95, 34, math.sin(a) * 95)
		camera.CFrame = CFrame.lookAt(from, P.tower + Vector3.new(0, 30, 0))
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end)

	local done = false
	local function go(isFresh)
		if done then
			return
		end
		done = true
		HUD.fade(true, 0.6).Completed:Wait()
		conn:Disconnect()
		root:Destroy()
		camera.CameraType = Enum.CameraType.Custom
		HUD.play.Visible = true
		HUD.fade(false, 0.8)
		onStart(isFresh)
	end
	if cont then
		cont.Activated:Connect(function()
			go(false)
		end)
	end
	local armed = false
	fresh.Activated:Connect(function()
		-- with a save, a second click is needed: it starts again from level 1
		if hasSave and not armed then
			armed = true
			for _, l in ipairs(fresh:GetChildren()) do
				if l:IsA("TextLabel") and l.TextSize < 20 then
					l.Text = "This erases your level " .. level .. " wizard. Click again to start over."
					l.TextColor3 = Color3.fromRGB(150, 30, 20)
				end
			end
			task.delay(4, function()
				armed = false
				for _, l in ipairs(fresh:GetChildren()) do
					if l:IsA("TextLabel") and l.TextSize < 20 then
						l.Text = "Start again from level 1"
						l.TextColor3 = Color3.fromRGB(42, 26, 12)
					end
				end
			end)
			return
		end
		go(true)
	end)
	help.Activated:Connect(function()
		HUD.message("WASD to move, mouse to look, click to cast, 1-5 to change spell, K for your Grimoire, E to use things, Space to jump.", C(255, 240, 210))
	end)
end

return Title
