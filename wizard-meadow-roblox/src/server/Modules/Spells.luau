-- Every spell in the Grimoire, cast on the server. Each spell has a form (how it is cast: a bolt,
-- a volley, a rune circle, a wall, a summoned spirit...) and a school (what it does to whatever
-- it hits: burn, freeze, stun, root, poison, launch, blow back, drain or heal).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Enemies = require(script.Parent.Enemies)
local Magic = require(script.Parent.Magic)
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))

local Spells = {}
local C = Color3.fromRGB
local M = Enum.Material
local lastCast = {}

-- ── looks ──
local function matFor(school)
	if school == "frost" then
		return M.Ice
	elseif school == "earth" then
		return M.Slate
	end
	return M.Neon
end

local function burst(pos, radius, color, t)
	local b = Util.ball(pos, 0.5, { Material = M.Neon, Color = color, CanCollide = false, CanQuery = false, Transparency = 0.15 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 2.5
	light.Brightness = 4
	light.Parent = b
	t = t or 0.45
	TweenService:Create(b, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * radius * 2, Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(t), { Brightness = 0 }):Play()
	Debris:AddItem(b, t + 0.1)
end

local function ring(pos, radius, color, t)
	local r = Util.cylinder(pos + Vector3.new(0, 0.2, 0), 0.4, 1, { Material = M.Neon, Color = color, CanCollide = false, CanQuery = false, Transparency = 0.2 })
	TweenService:Create(r, TweenInfo.new(t or 0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.4, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(r, (t or 0.5) + 0.1)
end

local function sparks(pos, color, n)
	local a = Util.part({ Size = Vector3.one, Position = pos, Transparency = 1, CanCollide = false, CanQuery = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	pe.Speed = NumberRange.new(10, 26)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Lifetime = NumberRange.new(0.4, 0.9)
	pe.Acceleration = Vector3.new(0, -25, 0)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(n or 30)
	Debris:AddItem(a, 1.2)
end

-- a rune circle drawn on the ground where a rune spell lands
local function runeCircle(pos, radius, color, t)
	local disc = Util.cylinder(pos + Vector3.new(0, 0.1, 0), 0.2, radius, { Material = M.Neon, Color = color, Transparency = 0.6, CanCollide = false, CanQuery = false })
	local inner = Util.cylinder(pos + Vector3.new(0, 0.15, 0), 0.22, radius * 0.75, { Material = M.SmoothPlastic, Color = C(20, 14, 30), Transparency = 0.5, CanCollide = false, CanQuery = false })
	TweenService:Create(disc, TweenInfo.new(t, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	TweenService:Create(inner, TweenInfo.new(t, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	Debris:AddItem(disc, t + 0.1)
	Debris:AddItem(inner, t + 0.1)
end

local function bolt(a, b, color)
	local prev = a
	for k = 1, 7 do
		local p = a:Lerp(b, k / 7)
		if k < 7 then
			p = p + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 5
		end
		local seg = Util.part({ Size = Vector3.new(0.4, 0.4, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Material = M.Neon, Color = color, CanCollide = false, CanQuery = false })
		TweenService:Create(seg, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		Debris:AddItem(seg, 0.35)
		prev = p
	end
end

-- ── hitting things: damage plus whatever the school does ──
local function hit(ctx, e, dmg)
	if e.dead then
		return
	end
	local school, player = ctx.school, ctx.player
	Enemies.damage(e, dmg, player, ctx.color)
	if school == "fire" then
		Enemies.dot(e, dmg * 0.12, 4, player, ctx.color)
	elseif school == "frost" then
		Enemies.freeze(e, e.cfg.boss and 0.6 or 1.8)
	elseif school == "storm" then
		Enemies.hold(e, e.cfg.boss and 0.25 or 0.8)
	elseif school == "nature" then
		Enemies.hold(e, e.cfg.boss and 0.5 or 2.2)
	elseif school == "poison" then
		Enemies.dot(e, dmg * 0.18, 5, player, ctx.color)
	elseif school == "earth" and not e.cfg.boss then
		Enemies.push(e, Vector3.new(0, 55, 0))
	elseif school == "wind" and not e.cfg.boss then
		local away = (e.root.Position - ctx.root.Position) * Vector3.new(1, 0, 1)
		Enemies.push(e, (away.Magnitude > 0.1 and away.Unit or Vector3.zAxis) * 70 + Vector3.new(0, 20, 0))
	elseif school == "shadow" or school == "light" then
		local _, hum = Util.alive(player)
		if hum then
			hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * (school == "shadow" and 0.2 or 0.06))
		end
	end
end

local function hitArea(ctx, pos, radius, dmg)
	for _, e in ipairs(Enemies.near(pos, radius)) do
		hit(ctx, e, dmg)
	end
end

-- a projectile that flies until it hits ground, a wall or a foe, then calls back
local function fly(ctx, from, velocity, size, gravity, life, onHit, homing)
	local ball = Util.ball(from, size, { Material = matFor(ctx.school), Color = ctx.color, CanCollide = false, CanQuery = false })
	local light = Instance.new("PointLight")
	light.Color = ctx.color
	light.Range = 12
	light.Parent = ball
	if ctx.school == "fire" then
		local f = Instance.new("Fire")
		f.Size = size * 3
		f.Heat = 0
		f.Parent = ball
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.player.Character, ball }
	local t, vel, conn = 0, velocity, nil
	conn = RunService.Heartbeat:Connect(function(dt)
		t = t + dt
		if homing then
			local target = homing()
			if target then
				local want = (target.root.Position - ball.Position).Unit * vel.Magnitude
				vel = vel:Lerp(want, math.min(1, dt * 4))
			end
		end
		vel = vel - Vector3.new(0, gravity * dt, 0)
		local step = vel * dt
		local r = workspace:Raycast(ball.Position, step, params)
		local foe = Enemies.near(ball.Position, size + 1)[1]
		if r or foe or t > life then
			conn:Disconnect()
			local p = r and r.Position or ball.Position
			ball:Destroy()
			onHit(p, foe)
			return
		end
		ball.Position = ball.Position + step
	end)
end

local function nearestFoes(pos, r, n)
	local list = Enemies.near(pos, r)
	table.sort(list, function(a, b)
		return (a.root.Position - pos).Magnitude < (b.root.Position - pos).Magnitude
	end)
	local out = {}
	for k = 1, math.min(n, #list) do
		out[k] = list[k]
	end
	return out
end

-- ── the forms ──
local F = {}

function F.bolt(ctx)
	fly(ctx, ctx.origin, ctx.dir * 150, 0.7, 0, 1.6, function(p, foe)
		burst(p, 4, ctx.color, 0.3)
		sparks(p, ctx.color, 16)
		hitArea(ctx, p, 4, ctx.power)
	end)
end

function F.volley(ctx)
	for k = -2, 2 do
		local d = (CFrame.lookAt(Vector3.zero, ctx.dir) * CFrame.Angles(0, math.rad(k * 7), 0)).LookVector
		task.delay((k + 2) * 0.04, function()
			fly(ctx, ctx.origin, d * 130, 0.45, 0, 1.4, function(p)
				sparks(p, ctx.color, 8)
				hitArea(ctx, p, 3, ctx.power * 0.7)
			end)
		end)
	end
end

function F.seekers(ctx)
	local targets = nearestFoes(ctx.aim, 50, 3)
	for k = 1, 3 do
		local target = targets[k] or targets[1]
		local d = (CFrame.lookAt(Vector3.zero, ctx.dir) * CFrame.Angles(math.rad(20), math.rad((k - 2) * 30), 0)).LookVector
		task.delay(k * 0.08, function()
			fly(ctx, ctx.origin, d * 60, 0.5, 0, 3, function(p)
				sparks(p, ctx.color, 10)
				hitArea(ctx, p, 3.5, ctx.power)
			end, function()
				return target and not target.dead and target or nil
			end)
		end)
	end
end

function F.lob(ctx)
	-- an arc that lands where you aim
	local g = 60
	local to = ctx.aim - ctx.origin
	local flat = Vector3.new(to.X, 0, to.Z)
	local T = math.clamp(flat.Magnitude / 70, 0.35, 1.4)
	local v = Vector3.new(to.X / T, (to.Y + 0.5 * g * T * T) / T, to.Z / T)
	fly(ctx, ctx.origin, v, ctx.form == "boulder" and 1.6 or 1, g, 3, function(p)
		burst(p, ctx.radius, ctx.color)
		ring(p, ctx.radius * 1.2, ctx.color)
		sparks(p, ctx.color, 30)
		hitArea(ctx, p, ctx.radius, ctx.power)
	end)
end
F.boulder = F.lob

function F.beam(ctx)
	local len = 90
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.player.Character }
	local r = workspace:Raycast(ctx.origin, ctx.dir * len, params)
	local stop = r and (r.Position - ctx.origin).Magnitude or len
	local beam = Util.part({ Size = Vector3.new(1.2, 1.2, stop), CFrame = CFrame.lookAt(ctx.origin + ctx.dir * stop / 2, ctx.origin + ctx.dir * stop), Material = M.Neon, Color = ctx.color, CanCollide = false, CanQuery = false })
	TweenService:Create(beam, TweenInfo.new(0.5), { Size = Vector3.new(0.1, 0.1, stop), Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.55)
	for _, e in pairs(Enemies.near(ctx.origin + ctx.dir * stop / 2, stop / 2 + 2)) do
		local rel = e.root.Position - ctx.origin
		local along = rel:Dot(ctx.dir)
		if along > 0 and along < stop + 2 and (rel - ctx.dir * along).Magnitude < 4 + e.root.Size.X / 2 then
			hit(ctx, e, ctx.power)
		end
	end
end

function F.chain(ctx)
	local hitSet, from = {}, ctx.origin
	local first = nearestFoes(ctx.aim, 25, 1)[1]
	local target = first
	for _ = 1, 4 do
		if not target then
			break
		end
		bolt(from, target.root.Position, ctx.color)
		hit(ctx, target, ctx.power)
		hitSet[target] = true
		from = target.root.Position
		target = nil
		for _, e in ipairs(nearestFoes(from, 40, 6)) do
			if not hitSet[e] then
				target = e
				break
			end
		end
	end
	if not first then
		bolt(ctx.origin, ctx.aim, ctx.color)
	end
end

function F.cone(ctx)
	-- breath: everything in front of you, within reach
	for k = 1, 10 do
		local d = (CFrame.lookAt(Vector3.zero, ctx.dir) * CFrame.Angles(math.rad(math.random(-12, 12)), math.rad(math.random(-28, 28)), 0)).LookVector
		task.delay(k * 0.03, function()
			local p = Util.ball(ctx.origin, 0.8, { Material = matFor(ctx.school), Color = ctx.color, CanCollide = false, CanQuery = false, Transparency = 0.2 })
			TweenService:Create(p, TweenInfo.new(0.5), { Position = ctx.origin + d * 32, Size = Vector3.one * 6, Transparency = 1 }):Play()
			Debris:AddItem(p, 0.55)
		end)
	end
	for _, e in ipairs(Enemies.near(ctx.origin, 34)) do
		local rel = (e.root.Position - ctx.origin)
		if rel.Unit:Dot(ctx.dir) > 0.75 then
			hit(ctx, e, ctx.power)
		end
	end
end

function F.nova(ctx)
	local p = ctx.root.Position - Vector3.new(0, 2.5, 0)
	ring(p, ctx.radius * 1.6, ctx.color, 0.5)
	burst(ctx.root.Position, ctx.radius * 0.6, ctx.color, 0.35)
	sparks(ctx.root.Position, ctx.color, 40)
	hitArea(ctx, ctx.root.Position, ctx.radius * 1.6, ctx.power)
end

function F.aura(ctx)
	local r = ctx.radius * 1.8
	local shell = Util.ball(ctx.root.Position, r, { Material = M.ForceField, Color = ctx.color, CanCollide = false, CanQuery = false, Anchored = true })
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local root = Util.alive(ctx.player)
		if not root or os.clock() - t0 > 6 then
			conn:Disconnect()
			shell:Destroy()
			return
		end
		shell.Position = root.Position
	end)
	for k = 1, 12 do
		task.delay(k * 0.5, function()
			local root = Util.alive(ctx.player)
			if root then
				hitArea(ctx, root.Position, r, ctx.power * 0.5)
			end
		end)
	end
end

-- a spirit (or a stone golem) that fights beside you for a while
function F.spirit(ctx)
	local golem = ctx.form == "golem"
	local life = 10 + ctx.spell.tier * 2
	local pos = golem and ctx.aim or ctx.root.Position + Vector3.new(3, 3, 0)
	local body = golem and Util.part({ Size = Vector3.new(5, 7, 4), Position = ctx.aim + Vector3.new(0, 3.5, 0), Material = M.Slate, Color = C(120, 110, 96), CanCollide = false })
		or Util.ball(pos, 1, { Material = M.Neon, Color = ctx.color, CanCollide = false, CanQuery = false })
	if golem then
		for _, sx in ipairs({ -1, 1 }) do
			Util.part({ Size = Vector3.new(2, 5, 2), Position = body.Position + Vector3.new(sx * 3.4, 0, 0), Material = M.Slate, Color = C(110, 100, 88), CanCollide = false, Parent = body })
			Util.part({ Size = Vector3.new(0.6, 0.6, 0.3), Position = body.Position + Vector3.new(sx * 0.9, 2.2, -2.05), Material = M.Neon, Color = ctx.color, CanCollide = false, Parent = body })
		end
	end
	local light = Instance.new("PointLight")
	light.Color = ctx.color
	light.Range = 14
	light.Parent = body
	local t0, nextHit = os.clock(), 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local root = Util.alive(ctx.player)
		if not root or os.clock() - t0 > life then
			conn:Disconnect()
			burst(body.Position, 4, ctx.color)
			body:Destroy()
			return
		end
		if not golem then
			local a = os.clock() * 2
			body.Position = body.Position:Lerp(root.Position + Vector3.new(math.cos(a) * 4, 3 + math.sin(a * 2) * 0.5, math.sin(a) * 4), math.min(1, dt * 5))
		end
		if os.clock() > nextHit then
			local foe = nearestFoes(body.Position, golem and 14 or 45, 1)[1]
			if foe then
				nextHit = os.clock() + (golem and 1.6 or 1)
				if golem then
					ring(body.Position - Vector3.new(0, 3.5, 0), 14, ctx.color, 0.4)
					hitArea(ctx, body.Position, 14, ctx.power)
				else
					bolt(body.Position, foe.root.Position, ctx.color)
					hit(ctx, foe, ctx.power)
				end
			end
		end
	end)
end
F.golem = F.spirit

function F.shield(ctx)
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = ctx.player.Character
	Debris:AddItem(ff, 3 + ctx.spell.tier)
	sparks(ctx.root.Position, ctx.color, 30)
end

function F.regen(ctx)
	local per = 6 + ctx.spell.tier * 5
	sparks(ctx.root.Position, ctx.color, 30)
	for k = 1, 6 do
		task.delay(k * 0.8, function()
			local root, hum = Util.alive(ctx.player)
			if hum then
				hum.Health = math.min(hum.MaxHealth, hum.Health + per)
				sparks(root.Position, ctx.color, 8)
			end
		end)
	end
end

function F.empower(ctx)
	ctx.player:SetAttribute("EmpoweredUntil", os.clock() + 8 + ctx.spell.tier * 2)
	burst(ctx.root.Position, 6, ctx.color, 0.6)
	sparks(ctx.root.Position, ctx.color, 40)
end

-- movement: the push is applied on the player's own machine, which owns their character
function F.dash(ctx)
	Net.get("Move"):FireClient(ctx.player, "dash", ctx.dir)
	task.delay(0.3, function()
		local root = Util.alive(ctx.player)
		if root then
			hitArea(ctx, root.Position, 8, ctx.power)
			sparks(root.Position, ctx.color, 20)
		end
	end)
end
function F.leap(ctx)
	Net.get("Move"):FireClient(ctx.player, "leap", ctx.dir)
	task.delay(1, function()
		local root = Util.alive(ctx.player)
		if root then
			ring(root.Position - Vector3.new(0, 2.5, 0), 16, ctx.color)
			hitArea(ctx, root.Position, 16, ctx.power)
		end
	end)
end
function F.glide(ctx)
	Net.get("Move"):FireClient(ctx.player, "glide", ctx.dir)
	sparks(ctx.root.Position, ctx.color, 20)
end

-- rune spells: a circle appears where you aim, then the magic happens there
function F.burst(ctx)
	runeCircle(ctx.aim, ctx.radius, ctx.color, 0.6)
	if ctx.school == "storm" then
		bolt(ctx.aim + Vector3.new(0, 80, 0), ctx.aim, ctx.color)
	end
	burst(ctx.aim, ctx.radius, ctx.color)
	sparks(ctx.aim, ctx.color, 30)
	hitArea(ctx, ctx.aim, ctx.radius, ctx.power)
	if ctx.school == "storm" then
		local from = ctx.aim
		for _, e in ipairs(nearestFoes(ctx.aim, 40, 3)) do
			bolt(from, e.root.Position, ctx.color)
			hit(ctx, e, ctx.power * 0.5)
			from = e.root.Position
		end
	end
end

function F.storm(ctx)
	runeCircle(ctx.aim, ctx.radius * 1.4, ctx.color, 3.5)
	for k = 1, 8 do
		task.delay(k * 0.35, function()
			local p = ctx.aim + Vector3.new(math.random(-1, 1) * ctx.radius, 0, math.random(-1, 1) * ctx.radius) * math.random()
			if ctx.school == "storm" then
				bolt(p + Vector3.new(0, 80, 0), p, ctx.color)
			else
				local rock = Util.ball(p + Vector3.new(0, 50, 0), 1.2, { Material = matFor(ctx.school), Color = ctx.color, CanCollide = false, CanQuery = false })
				TweenService:Create(rock, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = p }):Play()
				Debris:AddItem(rock, 0.32)
			end
			task.delay(0.3, function()
				burst(p, 5, ctx.color, 0.3)
				hitArea(ctx, p, 6, ctx.power)
			end)
		end)
	end
end

function F.field(ctx)
	local r = ctx.radius * 1.3
	local zone = Util.cylinder(ctx.aim + Vector3.new(0, 0.1, 0), 0.4, r, { Material = matFor(ctx.school), Color = ctx.color, Transparency = 0.45, CanCollide = false, CanQuery = false })
	sparks(ctx.aim, ctx.color, 30)
	for k = 1, 12 do
		task.delay(k * 0.5, function()
			hitArea(ctx, ctx.aim, r, ctx.power * 0.6)
		end)
	end
	TweenService:Create(zone, TweenInfo.new(6.5, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	Debris:AddItem(zone, 6.6)
end

local function wall(ctx, along)
	local right = ctx.dir:Cross(Vector3.yAxis).Unit
	local axis = along and Vector3.new(ctx.dir.X, 0, ctx.dir.Z).Unit or right
	local segs = {}
	for k = -3, 3 do
		local p = ctx.aim + axis * k * 3.2
		local s = Util.part({ Size = Vector3.new(3, 8, 2), CFrame = CFrame.lookAt(p + Vector3.new(0, -4, 0), p + Vector3.new(0, -4, 0) + axis:Cross(Vector3.yAxis)),
			Material = matFor(ctx.school), Color = ctx.color, Transparency = 0.15 })
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { CFrame = s.CFrame + Vector3.new(0, 8, 0) }):Play()
		segs[#segs + 1] = s
	end
	for k = 1, 12 do
		task.delay(k * 0.5, function()
			for _, s in ipairs(segs) do
				hitArea(ctx, s.Position, 4, ctx.power * 0.5)
			end
		end)
	end
	task.delay(6.5, function()
		for _, s in ipairs(segs) do
			TweenService:Create(s, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			Debris:AddItem(s, 0.45)
		end
	end)
end
function F.wallp(ctx)
	wall(ctx, false)
end
function F.wallz(ctx)
	wall(ctx, true)
end

function F.vortex(ctx)
	local r = ctx.radius * 1.6
	runeCircle(ctx.aim, r, ctx.color, 3)
	local core = Util.ball(ctx.aim + Vector3.new(0, 3, 0), 1, { Material = M.Neon, Color = ctx.color, CanCollide = false, CanQuery = false })
	TweenService:Create(core, TweenInfo.new(2.5), { Size = Vector3.one * 6 }):Play()
	for k = 1, 10 do
		task.delay(k * 0.25, function()
			for _, e in ipairs(Enemies.near(ctx.aim, r * 1.3)) do
				if not e.cfg.boss then
					local pull = (ctx.aim - e.root.Position) * Vector3.new(1, 0, 1)
					Enemies.push(e, pull * 2.5 + Vector3.new(0, 6, 0))
				end
				hit(ctx, e, ctx.power * 0.25)
			end
		end)
	end
	task.delay(2.7, function()
		core:Destroy()
		burst(ctx.aim, r, ctx.color, 0.5)
		hitArea(ctx, ctx.aim, r, ctx.power)
	end)
end

function F.comet(ctx)
	runeCircle(ctx.aim, ctx.radius * 1.4, ctx.color, 1.2)
	local sky = ctx.aim + Vector3.new(-30, 110, -30)
	local rock = Util.ball(sky, 3.5, { Material = matFor(ctx.school), Color = ctx.color, CanCollide = false, CanQuery = false })
	local f = Instance.new("Fire")
	f.Size = 10
	f.Color = ctx.color
	f.Parent = rock
	local tw = TweenService:Create(rock, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = ctx.aim })
	tw:Play()
	tw.Completed:Connect(function()
		rock:Destroy()
		burst(ctx.aim, ctx.radius * 1.4, ctx.color, 0.7)
		ring(ctx.aim, ctx.radius * 2, ctx.color, 0.7)
		sparks(ctx.aim, ctx.color, 70)
		hitArea(ctx, ctx.aim, ctx.radius * 1.4, ctx.power)
	end)
end

function F.spikes(ctx)
	local flat = Vector3.new(ctx.dir.X, 0, ctx.dir.Z).Unit
	local start = Vector3.new(ctx.root.Position.X, ctx.aim.Y, ctx.root.Position.Z)
	for k = 1, 8 do
		task.delay(k * 0.06, function()
			local p = start + flat * (4 + k * 4)
			local s = Util.part({ Size = Vector3.new(1.6, 6, 1.6), CFrame = CFrame.new(p - Vector3.new(0, 3, 0)) * CFrame.Angles(math.random() * 0.4 - 0.2, math.random() * 6, 0), Material = matFor(ctx.school), Color = ctx.color })
			TweenService:Create(s, TweenInfo.new(0.15), { CFrame = s.CFrame + Vector3.new(0, 4, 0) }):Play()
			hitArea(ctx, p, 4.5, ctx.power)
			task.delay(1.2, function()
				TweenService:Create(s, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				Debris:AddItem(s, 0.35)
			end)
		end)
	end
end

function Spells.start()
	Net.get("Cast").OnServerEvent:Connect(function(player, slot, aim, origin)
		local st = Magic.state[player]
		local root = Util.alive(player)
		local function finite(v)
			return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
		end
		if not st or not root or not finite(aim) or type(slot) ~= "number" then
			return
		end
		if not finite(origin) then
			origin = nil
		end
		local i = st.equip[slot]
		local spell = i and Book.Spells[i]
		local rank = i and st.rank[i] or 0
		if not spell or rank <= 0 then
			return
		end
		local key = player.UserId .. ":" .. i
		local now = os.clock()
		if lastCast[key] and now - lastCast[key] < Book.cooldown(i, rank) * 0.9 then
			return
		end
		lastCast[key] = now
		if typeof(origin) ~= "Vector3" or (origin - root.Position).Magnitude > 9 then
			origin = root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 2
		end
		if (aim - root.Position).Magnitude > 160 then
			aim = root.Position + (aim - root.Position).Unit * 160
		end
		local dir = aim - origin
		dir = dir.Magnitude > 0.1 and dir.Unit or root.CFrame.LookVector
		local power = Book.power(i, rank)
		if (player:GetAttribute("EmpoweredUntil") or 0) > now then
			power = power * 1.5
		end
		local ctx = { player = player, root = root, spell = spell, school = spell.school, form = spell.form, color = spell.color,
			power = power, radius = spell.radius * (1 + 0.08 * (rank - 1)), aim = aim, origin = origin, dir = dir }
		local fn = F[spell.form] or F.bolt
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn("[Wizard Meadow] spell " .. spell.name .. " failed: " .. tostring(err))
		end
	end)
end

return Spells
