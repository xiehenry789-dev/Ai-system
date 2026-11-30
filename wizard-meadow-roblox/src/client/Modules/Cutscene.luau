-- Cutscenes: the camera flies between shots while the story is told underneath.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local HUD = require(script.Parent.HUD)

local Cutscene = { playing = false }
local P = Config.Places
local camera = workspace.CurrentCamera

local function view(from, at)
	return CFrame.lookAt(from, at)
end

-- each shot: start and end camera, how long, and an optional line of story
local SCENES = {}
function SCENES.waking()
	local w, t = P.wards[1], P.tower
	local lines = Config.Story[1].intro
	return {
		{ view(w + Vector3.new(-60, 30, 50), w + Vector3.new(0, 8, 0)), view(w + Vector3.new(-30, 16, 30), w + Vector3.new(0, 8, 0)), 6, lines[1] },
		{ view(w + Vector3.new(30, 10, 30), w + Vector3.new(0, 6, 0)), view(w + Vector3.new(20, 6, 18), w + Vector3.new(0, 6, 0)), 5, lines[2] },
		{ view(t + Vector3.new(90, 20, 90), t + Vector3.new(0, 40, 0)), view(t + Vector3.new(50, 8, 50), t + Vector3.new(0, 55, 0)), 6, lines[3] },
	}
end
function SCENES.hollow()
	local h = P.hollow
	local lines = Config.Story[2].intro
	return {
		{ view(h + Vector3.new(-160, 90, 160), h), view(h + Vector3.new(-70, 40, 70), h), 6, lines[1] },
		{ view(h + Vector3.new(0, 14, 30), h + Vector3.new(0, 16, -30)), view(h + Vector3.new(0, 18, -6), h + Vector3.new(0, 20, -30)), 6, lines[2] },
	}
end
function SCENES.kingDone()
	local h = P.hollow
	local lines = Config.Story[3].intro
	return {
		{ view(h + Vector3.new(40, 10, 40), h), view(h + Vector3.new(60, 90, 60), h), 6, lines[1] },
		{ view(P.wards[2] + Vector3.new(40, 40, 40), P.wards[2]), view(P.wards[2] + Vector3.new(20, 14, 20), P.wards[2] + Vector3.new(0, 6, 0)), 6, lines[2] },
	}
end
function SCENES.ending()
	local lines = Config.Story[4].intro
	return {
		{ view(P.wards[3] + Vector3.new(50, 30, 50), P.wards[3] + Vector3.new(0, 60, 0)), view(P.wards[3] + Vector3.new(30, 60, 30), P.wards[3] + Vector3.new(0, 140, 0)), 6, lines[1] },
		{ view(P.tower + Vector3.new(150, 80, 220), P.village), view(P.tower + Vector3.new(220, 120, 260), P.tower), 8, lines[2] },
	}
end

function Cutscene.play(name, done)
	local shots = SCENES[name] and SCENES[name]()
	if not shots or Cutscene.playing then
		if done then
			done()
		end
		return
	end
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
			camera.CFrame = s[1]
			HUD.fade(false, 0.7)
			if s[4] then
				HUD.say(s[4])
			end
			local tw = TweenService:Create(camera, TweenInfo.new(s[3], Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = s[2] })
			tw:Play()
			local t0 = os.clock()
			while os.clock() - t0 < s[3] - 0.6 and not skipped do
				task.wait()
			end
			HUD.fade(true, 0.6).Completed:Wait()
			tw:Cancel()
		end
		conn:Disconnect()
		HUD.subtitle.TextTransparency = 1
		HUD.letterbox(false)
		camera.CameraType = Enum.CameraType.Custom
		HUD.fade(false, 0.8)
		Cutscene.playing = false
		if done then
			done()
		end
	end)
end

return Cutscene
