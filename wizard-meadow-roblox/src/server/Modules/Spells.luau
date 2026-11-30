-- Spells, cast on the server so nobody can cheat their damage up.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Enemies = require(script.Parent.Enemies)
local Progress = require(script.Parent.Progress)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Spells = {}
local C = Color3.fromRGB
local M = Enum.Material
local lastCast = {}

-- a bright sphere that swells and fades: every explosion uses it
local function burst(pos, radius, color, t)
	local b = Util.ball(pos, 0.5, { Material = M.Neon, Color = color, CanCollide = false, CanQuery = false, Transparency = 0.1 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 3
	light.Brightness = 4
	light.Parent = b
	TweenService:Create(b, TweenInfo.new(t or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(t or 0.45), { Brightness = 0 }):Play()
	Debris:AddItem(b, (t or 0.45) + 0.1)
end

local function sparks(pos, color, n)
	local a = Util.part({ Size = Vector3.new(1, 1, 1), Position = pos, Transparency = 1, CanCollide = false, CanQuery = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	pe.Speed = NumberRange.new(10, 26)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Lifetime = NumberRange.new(0.4, 0.9)
	pe.Acceleration = Vector3.new(0, -30, 0)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(n or 30)
	Debris:AddItem(a, 1.2)
end

local function hurtArea(player, pos, radius, dmg, color)
	for _, e in ipairs(Enemies.near(pos, radius)) do
		Enemies.damage(e, dmg, player, color)
	end
end

local cast = {}

function cast.fireball(player, s, root, aim, origin)
	local from = origin or (root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 2)
	local dir = (aim - from)
	dir = dir.Magnitude > 0.1 and dir.Unit or root.CFrame.LookVector
	local ball = Util.ball(from, 0.9, { Material = M.Neon, Color = s.color, CanCollide = false, CanQuery = false })
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 0
	fire.Parent = ball
	local light = Instance.new("PointLight")
	light.Color = s.color
	light.Range = 16
	light.Parent = ball
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, ball }
	local t, conn = 0, nil
	conn = RunService.Heartbeat:Connect(function(dt)
		t = t + dt
		local step = dir * 130 * dt
		local hit = workspace:Raycast(ball.Position, step, params)
		local nearFoe = Enemies.near(ball.Position, 2)[1]
		if hit or nearFoe or t > 2 then
			conn:Disconnect()
			local p = hit and hit.Position or ball.Position
			ball:Destroy()
			burst(p, s.radius, s.color)
			sparks(p, s.color, 24)
			hurtArea(player, p, s.radius, s.damage, s.color)
			return
		end
		ball.Position = ball.Position + step
	end)
end

function cast.frost(player, s, root)
	local p = root.Position - Vector3.new(0, 2.5, 0)
	local ring = Util.cylinder(p, 0.4, 2, { Material = M.Ice, Color = s.color, CanCollide = false, CanQuery = false, Transparency = 0.2 })
	TweenService:Create(ring, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = Vector3.new(0.4, s.radius * 2, s.radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.5)
	sparks(root.Position, s.color, 40)
	for _, e in ipairs(Enemies.near(root.Position, s.radius)) do
		Enemies.damage(e, s.damage, player, s.color)
		Enemies.freeze(e, e.cfg.boss and s.freeze * 0.4 or s.freeze)
		-- a shell of ice for as long as they are frozen
		local ice = Util.part({ Size = e.root.Size * 1.8 + Vector3.new(1, 3, 1), CFrame = e.root.CFrame, Material = M.Ice, Color = s.color, Transparency = 0.45, CanCollide = false, CanQuery = false })
		Debris:AddItem(ice, e.cfg.boss and s.freeze * 0.4 or s.freeze)
	end
end

-- a jagged bolt between two points
local function bolt(a, b, color)
	local n = 7
	local prev = a
	for k = 1, n do
		local t = k / n
		local p = a:Lerp(b, t)
		if k < n then
			p = p + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6
		end
		local seg = Util.part({ Size = Vector3.new(0.4, 0.4, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Material = M.Neon, Color = color, CanCollide = false, CanQuery = false })
		TweenService:Create(seg, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		Debris:AddItem(seg, 0.35)
		prev = p
	end
end

function cast.lightning(player, s, root, aim)
	if (aim - root.Position).Magnitude > 140 then
		aim = root.Position + (aim - root.Position).Unit * 140
	end
	bolt(aim + Vector3.new(0, 90, 0), aim, s.color)
	burst(aim, s.radius, s.color, 0.3)
	sparks(aim, s.color, 30)
	local hit = {}
	for _, e in ipairs(Enemies.near(aim, s.radius)) do
		Enemies.damage(e, s.damage, player, s.color)
		hit[e] = true
	end
	-- the bolt jumps on to the nearest foes nobody has hit yet
	local from = aim
	for _ = 1, s.chain do
		local best, bd
		for _, e in ipairs(Enemies.near(from, 40)) do
			local d = (e.root.Position - from).Magnitude
			if not hit[e] and (not bd or d < bd) then
				best, bd = e, d
			end
		end
		if not best then
			break
		end
		bolt(from, best.root.Position, s.color)
		Enemies.damage(best, s.damage * 0.6, player, s.color)
		hit[best] = true
		from = best.root.Position
	end
end

function cast.mend(player, s, root)
	local _, hum = Util.alive(player)
	hum.Health = math.min(hum.MaxHealth, hum.Health + s.heal)
	sparks(root.Position, s.color, 40)
	burst(root.Position, 5, s.color, 0.6)
end

function cast.meteor(player, s, root, aim)
	local sky = aim + Vector3.new(-40, 120, -40)
	local rock = Util.ball(sky, 4, { Material = M.Basalt, Color = C(70, 50, 40), CanCollide = false, CanQuery = false })
	local fire = Instance.new("Fire")
	fire.Size = 12
	fire.Parent = rock
	local tw = TweenService:Create(rock, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = aim })
	tw:Play()
	tw.Completed:Connect(function()
		rock:Destroy()
		burst(aim, s.radius, s.color, 0.7)
		sparks(aim, C(255, 160, 80), 70)
		hurtArea(player, aim, s.radius, s.damage, s.color)
	end)
end

function Spells.start()
	Net.get("Cast").OnServerEvent:Connect(function(player, id, aim, origin)
		local s = Config.SpellById[id]
		local root = Util.alive(player)
		if not s or not root or typeof(aim) ~= "Vector3" then
			return
		end
		if (player:GetAttribute("Level") or 1) < s.level then
			return
		end
		local key = player.UserId .. id
		local now = os.clock()
		if lastCast[key] and now - lastCast[key] < s.cooldown * 0.9 then
			return
		end
		lastCast[key] = now
		-- the spell leaves from the tip of your staff, if that is really where your staff is
		if typeof(origin) ~= "Vector3" or (origin - root.Position).Magnitude > 9 then
			origin = nil
		end
		cast[id](player, s, root, aim, origin)
	end)
end

return Spells
