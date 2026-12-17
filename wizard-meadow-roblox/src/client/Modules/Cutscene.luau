-- Cutscenes: the camera flies between shots while the story is told underneath.
-- The opening shows a ward's light dying, monsters gathering, the tower, and your eyes opening.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local HUD = require(script.Parent.HUD)

local Cutscene = { playing = false }
local P = Config.Places
local camera = workspace.CurrentCamera
local player = Players.LocalPlayer
local C = Color3.fromRGB

local function view(from, at)
	return CFrame.lookAt(from, at)
end

-- a column of light on a ward stone, only on your screen, that can be made to die
local function lightColumn(pos)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = C(255, 220, 150)
	p.Size = Vector3.new(3, 160, 3)
	p.Position = pos + Vector3.new(0, 80, 0)
	p.Transparency = 0.2
	p.Parent = workspace
	local l = Instance.new("PointLight")
	l.Color = p.Color
	l.Range = 60
	l.Brightness = 4
	l.Parent = p
	return p, l
end

-- each shot: { from, to, seconds, line, start(), during(u) }
local SCENES = {}
function SCENES.waking()
	local w, t, camp = P.stones, P.tower, P.camps[1]
	local L = Config.Story[1].intro
	local col, light
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Parent = Lighting
	return {
		{ view(w + Vector3.new(-70, 34, 60), w + Vector3.new(0, 20, 0)), view(w + Vector3.new(-40, 18, 36), w + Vector3.new(0, 14, 0)), 3.6, L[1],
			function()
				col, light = lightColumn(w)
			end },
		{ view(w + Vector3.new(34, 8, 26), w + Vector3.new(0, 14, 0)), view(w + Vector3.new(26, 5, 18), w + Vector3.new(0, 16, 0)), 3.5, L[2], nil,
			function(u)
				-- the light stutters, then goes out, and the world darkens
				if col then
					local on = u < 0.35 or (u < 0.7 and math.random() < 0.5)
					col.Transparency = on and 0.2 or 1
					light.Brightness = on and 4 * (1 - u) or 0
				end
				cc.Brightness = -0.15 * math.clamp((u - 0.6) / 0.3, 0, 1)
				cc.Saturation = -0.3 * math.clamp((u - 0.6) / 0.3, 0, 1)
			end },
		{ view(camp + Vector3.new(14, 6, 18), camp + Vector3.new(0, 3, 0)), view(camp + Vector3.new(9, 3, 12), camp + Vector3.new(0, 4, 0)), 3.4, L[3] },
		{ view(t + Vector3.new(70, 12, 80), t + Vector3.new(0, 50, 0)), view(t + Vector3.new(44, 14, 61), t + Vector3.new(0, 43, 0)), 3.8, L[4],
			function()
				if col then
					col:Destroy()
				end
				TweenService:Create(cc, TweenInfo.new(3), { Brightness = 0, Saturation = 0 }):Play()
			end },
		{ "eyes", nil, 3, L[5] },
		cleanup = function()
			if col then
				col:Destroy()
			end
			cc:Destroy()
		end,
	}
end
function SCENES.hollow()
	local h = P.hollow
	local L = Config.Story[2].intro
	return {
		{ view(h + Vector3.new(-170, 90, 170), h), view(h + Vector3.new(-80, 44, 80), h), 6, L[1] },
		{ view(h + Vector3.new(0, 14, 20), h + Vector3.new(0, 18, -30)), view(h + Vector3.new(0, 20, -4), h + Vector3.new(0, 24, -30)), 6, L[2] },
	}
end
function SCENES.kingDone()
	local h = P.hollow
	local L = Config.Story[3].intro
	return {
		{ view(h + Vector3.new(40, 10, 40), h), view(h + Vector3.new(60, 100, 60), h), 6, L[1] },
		{ view(P.tower + Vector3.new(80, 95, 90), P.tower), view(P.tower + Vector3.new(65, 88, 70), P.tower), 4.5, L[2] },
		{ view(P.wards[2] + Vector3.new(40, 40, 40), P.wards[2]), view(P.wards[2] + Vector3.new(20, 14, 20), P.wards[2] + Vector3.new(0, 6, 0)), 6, L[3] },
		{ view(P.stones + Vector3.new(35, 21, 36), P.stones), view(P.stones + Vector3.new(27, 18, 32), P.stones), 4.5, L[4] },
	}
end
function SCENES.ending()
	local L = Config.Story[4].intro
	return {
		{ view(P.wards[1] + Vector3.new(50, 30, 50), P.wards[1] + Vector3.new(0, 60, 0)), view(P.wards[1] + Vector3.new(30, 60, 30), P.wards[1] + Vector3.new(0, 140, 0)), 6, L[1] },
		{ view(P.tower + Vector3.new(150, 80, 220), P.village), view(P.tower + Vector3.new(220, 120, 260), P.tower), 8, L[2] },
		title = "Meadowvale",
	}
end

-- lying on your back, looking up; then the eyelids open
local function eyes(seconds, skipped)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local at = head and head.Position or P.tower
	camera.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.5, 0), at + Vector3.new(0.2, 10, -3))
	local blink = { { 0.2, 0.9 }, { 0.35, 0 }, { 0.45, 0.7 }, { 0.6, 0 } }
	local t0 = os.clock()
	while os.clock() - t0 < seconds and not skipped() do
		local u = (os.clock() - t0) / seconds
		local tr = 1
		for _, b in ipairs(blink) do
			if u < b[1] then
				tr = b[2]
				break
			end
		end
		HUD.black.BackgroundTransparency = tr
		camera.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.5, 0), at + Vector3.new(0.2, 10 - u * 9.5, -3 - u * 6))
		task.wait()
	end
end

function Cutscene.play(name, done)
	local shots = not Cutscene.playing and SCENES[name] and SCENES[name]()
	if not shots or Cutscene.playing then
		if done then
			done()
		end
		return
	end
	local previous = camera.CFrame
	Cutscene.playing = true
	local skipped = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			skipped = true
		end
	end)
	task.spawn(function()
		HUD.fade(true, 0.5).Completed:Wait()
		camera.CameraType = Enum.CameraType.Scriptable
		HUD.letterbox(true)
		for _, s in ipairs(shots) do
			if skipped then
				break
			end
			if s[4] then
				HUD.say(s[4])
			end
			if s[1] == "eyes" then
				eyes(s[3], function()
					return skipped
				end)
			else
				if (camera.CFrame.Position - s[1].Position).Magnitude > 500 then
					task.spawn(function()
						pcall(function() player:RequestStreamAroundAsync(s[1].Position, 3) end)
					end)
				end
				camera.CFrame = s[1]
				if s[5] then
					s[5]()
				end
				HUD.fade(false, 0.8)
				local tw = TweenService:Create(camera, TweenInfo.new(s[3], Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = s[2] })
				tw:Play()
				local t0 = os.clock()
				while os.clock() - t0 < s[3] - 0.6 and not skipped do
					if s[6] then
						s[6]((os.clock() - t0) / s[3])
					end
					task.wait()
				end
				HUD.fade(true, 0.6).Completed:Wait()
				tw:Cancel()
			end
		end
		conn:Disconnect()
		if shots.cleanup then
			shots.cleanup()
		end
		HUD.subtitle.TextTransparency = 1
		HUD.subtitle.Text = ""
		HUD.letterbox(false)
		-- Skipping any shot should hand the player the same first view.
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local subject = character and character:FindFirstChildOfClass("Humanoid")
		if subject then camera.CameraSubject = subject end
		if head and name == "waking" then
			camera.CFrame = CFrame.lookAt(head.Position, Config.Beacons[1])
		elseif head then
			camera.CFrame = CFrame.new(head.Position) * previous.Rotation
		end
		camera.CameraType = Enum.CameraType.Custom
		HUD.fade(false, 0.8)
		if shots.title then
			HUD.bigTitle(shots.title)
		end
		Cutscene.playing = false
		if done then
			done()
		end
	end)
end

return Cutscene
