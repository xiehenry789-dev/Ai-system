-- The wings live on each client. Only achievement counts and visibility cross the network.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Rules = require(RS.Shared.StarRules)
local Perf = require(script.Parent.Perf)
local Star = {}
local C, V = Color3.fromRGB, Vector3.new
local me, wings = Players.LocalPlayer, {}
local camera = workspace.CurrentCamera
local function part(model, size, color, glass)
	local p = Instance.new("Part")
	p.Name = "Starlight"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = glass and Enum.Material.Glass or Enum.Material.Neon
	p.Size, p.Color, p.Transparency, p.Parent = size, color, glass and 0.18 or 0.06, model
	return p
end
local function clear(p)
	if wings[p] then
		wings[p].model:Destroy()
		wings[p] = nil
	end
end
local function outfit(parent, root, tier, tint)
	local model = Instance.new("Model")
	model.Name, model.Parent = "CometWings", parent
	local list = {}
	for _, side in ipairs({-1, 1}) do
		for i = 1, 3 + tier do
			local length = 3.6 - (i - 1) * 0.34
			local feather = part(model, V(0.33, length, 0.2), tint:Lerp(C(41, 43, 109), 0.37), true)
			local jewel = part(model, V(0.32, 0.32, 0.32), i == 1 and C(255, 225, 140) or tint)
			local edge = part(model, V(0.065, length * 0.82, 0.085), tint)
			list[#list+1] = { side, i, length, feather, jewel, edge }
		end
	end
	return { model = model, root = root, tier = tier, list = list }
end
local function pose(rig, at, age)
	local flap = 0.28 + math.sin(age * 2.5) * 0.15
	local left = at * CFrame.new(-0.42,0.46,0.68) * CFrame.Angles(0, flap, 0)
	local right = at * CFrame.new(0.42,0.46,0.68) * CFrame.Angles(0, -flap, 0)
	for _, it in ipairs(rig.list) do
		local side, i, l = it[1], it[2], it[3]
		local axis = (side < 0 and left or right) * CFrame.Angles(0, 0, -side * (0.87 + (i - 1) * 0.295))
		it[4].CFrame = axis * CFrame.new(0, l / 2 + 0.36, 0)
		it[5].CFrame = axis * CFrame.new(0, l + 0.68, 0) * CFrame.Angles(0, 0, math.pi/4)
		it[6].CFrame = axis * CFrame.new(0, l / 2 + 0.42, 0.11)
	end
end

function Star.preview(viewport, tier, tint)
	local rig = outfit(viewport, nil, tier, tint)
	pose(rig, CFrame.new(), 0)
	local core = part(rig.model, V(0.85,0.85,0.85), C(255,224,142))
	core.CFrame = CFrame.new(0,0.55,0.72) * CFrame.Angles(0,0,math.pi/4)
	local lens = Instance.new("Camera")
	lens.FieldOfView = 38
	lens.CFrame = CFrame.lookAt(V(0,1.75,16), V(0,1.75,0))
	lens.Parent = viewport
	viewport.CurrentCamera = lens
end

local function wingsForFriends()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= me then
			local tier, _, tint = Rules.style(p)
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or tier == 0 or p:GetAttribute("HideStars") or not p:GetAttribute("Playing")
				or (root.Position - camera.CFrame.Position).Magnitude > (Perf.low and 65 or 145) then
				clear(p)
			elseif not wings[p] or wings[p].root ~= root or wings[p].tier ~= tier then
				clear(p)
				wings[p] = outfit(camera, root, tier, tint)
			end
		end
	end
end

function Star.start(viewmodel, canAct)
	local sparks, current = {}, 0
	local charm = Instance.new("Folder")
	charm.Name = "CometCharm"
	local age, acc = 0, 0
	Players.PlayerRemoving:Connect(clear)
	Run:BindToRenderStep("StarfallWings", Enum.RenderPriority.Camera.Value + 4, function(dt)
		age, acc = age + dt, acc + dt
		if acc > 0.4 then
			acc = 0
			wingsForFriends()
			local tier, _, tint = Rules.style(me)
			if me:GetAttribute("HideStars") then tier = 0 end
			if current ~= tier then
				current = tier
				for _, p in ipairs(sparks) do p:Destroy() end
				sparks = {}
				if tier > 0 then
					for i = 1, 2 + tier do
						sparks[i] = part(charm, V(0.053,0.053,0.053), i == 1 and C(255,221,132) or tint)
					end
				end
			end
		end
		local active = current > 0 and canAct() and viewmodel.visible and me.Character
			and me.Character:FindFirstChild("HumanoidRootPart") and camera.CameraType == Enum.CameraType.Custom
		charm.Parent = active and camera or nil
		if active then
			local center = CFrame.new(viewmodel.tip()) * camera.CFrame.Rotation
			for i, p in ipairs(sparks) do
				local a = age * 1.8 + math.pi * 2 * i / #sparks
				p.CFrame = center * CFrame.Angles(0, 0, 0.42) * CFrame.new(math.cos(a) * 0.52, math.sin(a) * 0.22, math.sin(a) * 0.4)
					* CFrame.Angles(0, age, math.pi / 4)
			end
		end
		for p, rig in pairs(wings) do
			if not rig.root.Parent then
				clear(p)
			else
				pose(rig, rig.root.CFrame, age)
			end
		end
	end)
end
return Star
