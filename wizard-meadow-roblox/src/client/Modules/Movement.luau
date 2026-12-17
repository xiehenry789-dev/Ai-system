-- How the wizard moves, matched to the browser game (its numbers are in metres; 1 m = 3 studs):
-- walk 4.3 m/s, Shift to run 1.75x faster, a jump of about 1.3 m under 21 m/s² of gravity,
-- a gentle head bob and sway while walking, a dip when you land, and a small kick when you cast.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Movement = { state = { bob = 0, move = 0, yawVel = 0, pitchVel = 0, vy = 0 } }
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local S = 3
local WALK, RUN = 4.3 * S, 4.3 * 1.75 * S
local kick, land, applied = 0, 0, CFrame.new()
local running = false
Movement.sprint = false
local hasteUntil = 0
-- Haste: much faster, and higher jumps, for a while
function Movement.haste(seconds)
	hasteUntil = os.clock() + seconds
end

-- a shake from something going off nearby (0..1+)
local shakeAmt = 0
function Movement.shake(amount)
	shakeAmt = math.min(1.5, shakeAmt + amount)
end

function Movement.kick(rune)
	kick = math.min(0.045, kick + (rune and 0.008 or 0.014))
end

local function setup(char)
	local hum = char:WaitForChild("Humanoid")
	hum.WalkSpeed = WALK
	hum.UseJumpPower = false
	hum.JumpHeight = 1.3 * S
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed then
			local root = char:FindFirstChild("HumanoidRootPart")
			local fall = root and -root.AssemblyLinearVelocity.Y or 0
			land = math.min(0.9, math.max(land, fall * 0.012))
		end
	end)
end

function Movement.start()
	-- the browser game's gravity, for your own character only (it is simulated on your machine)
	workspace.Gravity = 21 * S
	camera.FieldOfView = 65
	player.CharacterAdded:Connect(setup)
	if player.Character then
		task.spawn(setup, player.Character)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL3) then
			running = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL3 then
			running = false
		end
	end)
	local lastLook = nil
	-- before the camera moves: take back last frame's kick and sway, so they never build up
	RunService:BindToRenderStep("WizardUndo", Enum.RenderPriority.Camera.Value - 1, function()
		camera.CFrame = camera.CFrame * applied:Inverse()
		applied = CFrame.new()
	end)
	-- after the camera moves: bob, sway, the cast kick and the landing dip
	RunService:BindToRenderStep("WizardMove", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root then
			return
		end
		local st = Movement.state
		local fast = os.clock() < hasteUntil and 1.6 or 1
		local frontier = math.abs(root.Position.X)<6250 and math.abs(root.Position.Z)<6250 and root.Position.X^2+root.Position.Z^2>840^2
		hum.WalkSpeed = (Movement.blocked and 0 or ((running or Movement.sprint) and hum.MoveDirection.Magnitude > 0.1) and (frontier and 42 or RUN) or WALK) * fast
		hum.JumpHeight = Movement.blocked and 0 or 1.3 * S * (fast > 1 and 1.8 or 1)
		local vel = root.AssemblyLinearVelocity
		local v = Vector3.new(vel.X, 0, vel.Z).Magnitude / S
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		st.vy = vel.Y / S
		st.move = st.move + ((grounded and math.min(1, v / 4.3) or 0) - st.move) * math.min(1, dt * 8)
		if grounded then
			st.bob = st.bob + v * dt * 1.72
		end
		-- how fast you are turning, for the staff's sway
		local look = camera.CFrame.LookVector
		if lastLook and dt > 0 then
			local yaw = math.atan2(-look.X, -look.Z) - math.atan2(-lastLook.X, -lastLook.Z)
			yaw = math.atan2(math.sin(yaw), math.cos(yaw))
			local pitch = math.asin(math.clamp(look.Y, -1, 1)) - math.asin(math.clamp(lastLook.Y, -1, 1))
			st.yawVel = st.yawVel + (math.clamp(yaw / dt * 0.02, -0.6, 0.6) - st.yawVel) * math.min(1, dt * 12)
			st.pitchVel = st.pitchVel + (math.clamp(pitch / dt * 0.02, -0.4, 0.4) - st.pitchVel) * math.min(1, dt * 12)
		end
		lastLook = look
		local m, b = st.move, st.bob
		hum.CameraOffset = Vector3.new(math.cos(b) * 0.03 * m * S, (math.sin(b * 2) * 0.048 * m - land * 0.25) * S, 0)
		land = land * math.exp(-dt * 6)
		kick = kick * math.exp(-dt * 10)
		if camera.CameraType == Enum.CameraType.Custom then
			shakeAmt = shakeAmt * math.exp(-dt * 7)
			local sh = shakeAmt * 0.03
			applied = CFrame.Angles(kick + (math.random() - 0.5) * sh, (math.random() - 0.5) * sh, math.cos(b) * 0.006 * m + (math.random() - 0.5) * sh)
			camera.CFrame = camera.CFrame * applied
		end
	end)
end

return Movement
