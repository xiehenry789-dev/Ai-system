-- The people of Meadowvale: villagers who wander the square, and residents who live their day indoors.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Assets = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Assets"))

local NPC = {}
local C = Color3.fromRGB
local NAMES = { "Mara", "Tobin", "Edda", "Fenn", "Hal", "Isolde", "Jory", "Kit", "Lark", "Mott", "Nell", "Osric", "Pim", "Rosa", "Tamsin", "Vera", "Wynn", "Bess", "Corin", "Juno", "Maud", "Gil" }
local SKIN = { C(234, 188, 150), C(208, 154, 116), C(168, 112, 80), C(120, 80, 56) }
local CLOTH = { C(122, 59, 46), C(62, 90, 122), C(106, 106, 58), C(138, 90, 42), C(78, 58, 106), C(90, 106, 74) }
local PANTS = { C(74, 58, 42), C(58, 58, 66), C(90, 74, 58) }

-- Roblox's own R15 animations
local ANIM = { idle = "rbxassetid://507766388", walk = "rbxassetid://507777826", sit = "rbxassetid://2506281703" }

local function isNight()
	return Lighting.ClockTime < 6.2 or Lighting.ClockTime > 19.2
end

-- a person built from a HumanoidDescription, so they move and animate like a player
function NPC.make(pos, name)
	local d = Instance.new("HumanoidDescription")
	local skin, cloth, pants = Util.pick(SKIN), Util.pick(CLOTH), Util.pick(PANTS)
	d.HeadColor = skin
	d.LeftArmColor = skin
	d.RightArmColor = skin
	d.TorsoColor = cloth
	d.LeftLegColor = pants
	d.RightLegColor = pants
	d.HeightScale = 0.92 + math.random() * 0.14
	local model = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	model.Name = name
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = 6
	model:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)))
	model.Parent = Util.folder("People", workspace)
	-- if the original villagers were imported, one of them rides on this (now invisible) body
	local look = Assets.get("Characters", "Villager" .. math.random(1, 4))
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if look and hrp then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
			elseif d:IsA("Decal") then
				d.Transparency = 1
			end
		end
		local feet = hrp.Position.Y - hrp.Size.Y / 2 - hum.HipHeight
		Assets.place(look, CFrame.new(hrp.Position.X, feet, hrp.Position.Z) * CFrame.Angles(0, math.pi, 0), model)
		for _, p in ipairs(Assets.parts(look)) do
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			Util.weld(hrp, p)
		end
	end
	model.PrimaryPart = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	model.PrimaryPart:SetNetworkOwner(nil)
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local tracks = {}
	for k, id in pairs(ANIM) do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok then
			tracks[k] = track
		end
	end
	local person = { model = model, hum = hum, root = model.PrimaryPart, head = model:FindFirstChild("Head"), tracks = tracks, name = name, talkUntil = 0 }
	if tracks.idle then
		tracks.idle:Play()
	end
	hum.Running:Connect(function(speed)
		if tracks.walk then
			if speed > 0.5 and not tracks.walk.IsPlaying then
				tracks.walk:Play()
			elseif speed <= 0.5 and tracks.walk.IsPlaying then
				tracks.walk:Stop()
			end
		end
	end)
	return person
end

local function say(p, player, text)
	if p.head then
		Net.bubble(player, p.head, text)
	end
end

local function face(p, player)
	local root = Util.alive(player)
	if root and not p.hum.Sit and not p.lying then
		local here = p.root.Position
		p.root.CFrame = CFrame.lookAt(here, Vector3.new(root.Position.X, here.Y, root.Position.Z))
	end
end

-- walk to a point and wait until arrived (or give up after a while)
local function walkTo(p, target, timeout)
	p.hum:MoveTo(target)
	local t0 = os.clock()
	while os.clock() - t0 < (timeout or 8) do
		if (Vector3.new(p.root.Position.X, 0, p.root.Position.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude < 1.6 then
			return true
		end
		task.wait(0.2)
		if p.talkUntil > os.clock() then
			p.hum:MoveTo(p.root.Position)
			while p.talkUntil > os.clock() do
				task.wait(0.2)
			end
			p.hum:MoveTo(target)
		end
	end
	return false
end

-- villagers wander the village square and gossip
function NPC.villager(center, radius)
	local p = NPC.make(center + Vector3.new(math.random(-10, 10), 0, math.random(-10, 10)), Util.pick(NAMES))
	local prompt = Util.prompt(p.root, "Talk", p.name, 0, 10)
	prompt.Triggered:Connect(function(player)
		p.talkUntil = os.clock() + 4
		face(p, player)
		say(p, player, isNight() and Util.pick(Config.NightLines) or Util.pick(Config.VillagerLines))
	end)
	task.spawn(function()
		while p.model.Parent do
			local a, r = math.random() * math.pi * 2, math.random() * radius
			walkTo(p, center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 10)
			task.wait(2 + math.random() * 6)
		end
	end)
	return p
end

-- residents keep to their own home: the hearth, the table, the window, the rug; bed at night
function NPC.resident(house)
	local cf = house.cf
	local function at(x, z)
		return (cf * CFrame.new(x, 1, z)).Position
	end
	local ix, iz = house.ix, house.iz
	local spots = house.spots or {
		hearth = at(ix - 5, -2),
		window = at(6, -iz + 2.5),
		rug = at(-2, -1),
		drawers = at(-ix + 4.5, iz - 3.5),
		bedside = at(-ix + 7, -iz + 6),
	}
	local p = NPC.make(spots.rug, Util.pick(NAMES))
	p.house = house
	local prompt = Util.prompt(p.root, "Talk", p.name, 0, 9)
	prompt.Triggered:Connect(function(player)
		if p.lying then
			say(p, player, Util.pick(Config.ResidentSleep))
			return
		end
		p.talkUntil = os.clock() + 5
		face(p, player)
		say(p, player, math.random() < 0.6 and Util.pick(Config.ResidentTalk) or Util.pick(Config.VillagerLines))
	end)
	local function standUp()
		if p.lying then
			p.lying = false
			p.root.Anchored = false
			p.model:PivotTo(CFrame.new(spots.bedside + Vector3.new(0, 3, 0)))
			p.hum.PlatformStand = false
		end
		if p.hum.Sit then
			p.hum.Sit = false
			p.hum.Jump = true
			task.wait(0.5)
		end
	end
	task.spawn(function()
		local order = { "hearth", "stool", "window", "rug", "drawers" }
		while p.model.Parent do
			if isNight() then
				if not p.lying then
					standUp()
					walkTo(p, spots.bedside, 10)
					-- lie down on the bed
					p.lying = true
					p.hum.PlatformStand = true
					p.root.Anchored = true
					p.model:PivotTo(house.bedTop * CFrame.new(0, 1.2, 0.4) * CFrame.Angles(-math.pi / 2, 0, 0))
				end
				task.wait(3)
			else
				standUp()
				local where = Util.pick(order)
				if where == "stool" then
					local seat = Util.pick(house.seats)
					if not seat.Occupant then
						walkTo(p, seat.Position + (seat.CFrame.LookVector * -2.5), 8)
						seat:Sit(p.hum)
					end
				else
					walkTo(p, spots[where], 9)
					if where == "hearth" then
						p.root.CFrame = CFrame.lookAt(p.root.Position, p.root.Position + house.cf.RightVector)
					end
				end
				task.wait(8 + math.random() * 10)
			end
		end
	end)
	return p
end

function NPC.greet(p, player)
	if p.lying then
		say(p, player, Util.pick(Config.ResidentSleep))
	else
		p.talkUntil = os.clock() + 4
		face(p, player)
		say(p, player, Util.pick(Config.ResidentGreet))
	end
end

return NPC
