-- Every spell in the Grimoire, cast on the server. Each spell has a form (how it is cast: a bolt,
-- a volley, a rune circle, a wall, a summoned spirit...) and a school (what it does to whatever
-- it hits: burn, freeze, stun, root, poison, launch, blow back, drain or heal).
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Enemies = require(script.Parent.Enemies)
local Magic = require(script.Parent.Magic)
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))

local Lanterns = require(script.Parent.Lanterns)
local Levels = require(ReplicatedStorage.Shared.Levels)
local Spells = {}
local C = Color3.fromRGB
local M = Enum.Material
local lastCast = setmetatable({}, { __mode = "k" })
local function horizontal(dir)
	local v = Vector3.new(dir.X, 0, dir.Z)
	return v.Magnitude > 0.001 and v.Unit or Vector3.zAxis
end

-- ── looks: every player's game draws them (client/Modules/SpellFX), the server only says what and where ──
local FX = Net.get("FX")
local function fx(...)
	FX:FireAllClients(...)
end
-- A single signature per cast, including delayed and multi-target spells.
local function imprint(ctx,pos)
	if ctx.imprinted then return end
	ctx.imprinted=true
	fx("inscription",pos,ctx.spell.index)
end
local function matFor(school)
	if school == "frost" then
		return M.Ice
	elseif school == "earth" then
		return M.Slate
	end
	return M.Neon
end
local function burst(ctx, pos, radius, color, t)
	fx("burst", pos, radius, color, ctx.school)
end
local function ring(ctx, pos, radius, color, t)
	fx("ring", pos, radius, color, ctx.school)
end
local function sparks(ctx, pos, color, n)
	fx("sparks", pos, color, n or 30, ctx.school)
end
-- a rune circle drawn on the ground where a rune spell lands
local function runeCircle(ctx, pos, radius, color, t)
	fx("rune", pos, radius, color, t, ctx.school)
end
local function bolt(ctx, a, b, color)
	fx("zap", a, b, color, ctx.school)
end

-- ── hitting things: damage plus whatever the school does ──
local function hit(ctx, e, dmg)
	if e.dead or not ctx.player.Parent then
		return
	end
	local school, player = ctx.school, ctx.player
	local frozen = e.iced and e.frozenUntil and os.clock() < e.frozenUntil
	local shatter = school == "fire" and frozen
	local weak = e.guardian and e.guardian.weak == school
	if weak then
		dmg = dmg * 1.35
	end
	if shatter then
		-- Enemies.damage already grants the 1.5x frozen multiplier.
		dmg = dmg * 1.5
		ring(ctx, e.root.Position, 7, C(143, 228, 255))
		sparks(ctx, e.root.Position, C(189, 244, 255), 28)
	end
	if not Enemies.damage(e, dmg, player, ctx.color) then return end
	imprint(ctx,e.root.Position)
	if shatter then
		e.iced = false
		e.frozenUntil = 0
	end
	if not ctx.confirmed or shatter or weak then
		ctx.confirmed = true
		if player.Parent then
			Net.get("Act"):FireClient(player, "hit", shatter and "Shatter" or weak and "Weak spot" or school == "frost" and "Frozen" or "", e.hum.Health <= 0)
		end
	end
	if e.dead or e.hum.Health <= 0 then
		return
	end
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
	imprint(ctx,pos)
	for _, e in ipairs(Enemies.near(pos, radius)) do
		hit(ctx, e, dmg)
	end
end

-- a projectile that flies until it hits ground, a wall or a foe, then calls back. The server only
-- works out where it is; every player's game draws it from the same start, speed and target.
local projId = 0
local function fly(ctx, from, velocity, size, gravity, life, onHit, homing)
	projId = projId + 1
	local id = projId
	local target = homing and homing()
	fx("proj", id, from, velocity, size, ctx.color, ctx.school, target and target.model or nil)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.player.Character, workspace:FindFirstChild("Enemies") }
	params.RespectCanCollide = true
	local t, vel, pos, conn = 0, velocity, from, nil
	conn = RunService.Heartbeat:Connect(function(dt)
		t = t + dt
		if homing then
			local tg = homing()
			if tg then
				local delta = tg.root.Position - pos
				local want = delta.Magnitude > 0.001 and delta.Unit * vel.Magnitude or vel
				vel = vel:Lerp(want, math.min(1, dt * 5))
			end
		end
		vel = vel - Vector3.new(0, gravity * dt, 0)
		local step = vel * dt
		local r = workspace:Raycast(pos, step, params)
		local travel = r and (r.Position - pos) or step
		local closest, foe = nil, nil
		local len2 = travel:Dot(travel)
		if len2 > 0.000001 then
			for _, e in pairs(Enemies.all) do
				if not e.dead then
					local delta = e.root.Position - pos
					local u = math.clamp(delta:Dot(travel) / len2, 0, 1)
					local radius = size + math.max(2, math.min(e.size.X, e.size.Z) * 0.48, e.size.Y * 0.36)
					if (delta - travel * u).Magnitude <= radius and (not closest or u < closest) then
						closest, foe = u, e
					end
				end
			end
		end
		if ctx.spell.index == 1 then
			local lamp = Lanterns.trace(ctx.player, pos, travel)
			if lamp and (not closest or lamp < closest) then
				closest, foe = lamp, nil
			end
		end
		if r or closest or t > life then
			conn:Disconnect()
			local p = pos + travel * (closest or 1)
			fx("projEnd", id, p)
			imprint(ctx,p)
			onHit(p, foe)
			return
		end
		pos = pos + step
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
	fly(ctx, ctx.origin, ctx.dir * 230, 0.7, 0, 1.2, function(p, foe)
		burst(ctx, p, 4, ctx.color, 0.3)
		sparks(ctx, p, ctx.color, 16)
		hitArea(ctx, p, 4, ctx.power)
	end)
end

function F.volley(ctx)
	local spread = (ctx.spell.index == 8 and ctx.rank >= 3) and 3 or 2
	for k = -spread, spread do
		local d = (CFrame.lookAt(Vector3.zero, ctx.dir) * CFrame.Angles(0, math.rad(k * 4), 0)).LookVector
		task.delay((k + spread) * 0.04, function()
			fly(ctx, ctx.origin, d * 210, 0.45, 0, 1, function(p)
				sparks(ctx, p, ctx.color, 8)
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
			fly(ctx, ctx.origin, d * 110, 0.5, 0, 2.2, function(p)
				sparks(ctx, p, ctx.color, 10)
				hitArea(ctx, p, 3.5, ctx.power)
			end, function()
				return target and not target.dead and target or nil
			end)
		end)
	end
end

function F.lob(ctx)
	-- straight and fast to where you aim, then it bursts
	local boulder = ctx.form == "boulder"
	fly(ctx, ctx.origin, ctx.dir * (boulder and 150 or 190), boulder and 1.6 or 1.1, 0, 1.6, function(p)
		if ctx.spell.index == 1 then
			Lanterns.impact(ctx.player, p)
		end
		burst(ctx, p, ctx.radius, ctx.color)
		ring(ctx, p, ctx.radius * 1.2, ctx.color)
		sparks(ctx, p, ctx.color, 30)
		hitArea(ctx, p, ctx.radius, ctx.power)
	end)
end
F.boulder = F.lob

function F.beam(ctx)
	local len = 90
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- the beam goes through monsters (it hits all of them in its path) and stops at walls and ground
	params.FilterDescendantsInstances = { ctx.player.Character, workspace:FindFirstChild("Enemies") }
	params.RespectCanCollide = true
	local r = workspace:Raycast(ctx.origin, ctx.dir * len, params)
	local stop = r and (r.Position - ctx.origin).Magnitude or len
	fx("beam", ctx.origin, ctx.origin + ctx.dir * stop, ctx.color, ctx.school)
	for _, e in pairs(Enemies.near(ctx.origin + ctx.dir * stop / 2, stop / 2 + 2)) do
		local rel = e.root.Position - ctx.origin
		local along = rel:Dot(ctx.dir)
		if along > 0 and along < stop + 2 and (rel - ctx.dir * along).Magnitude < 4 + (e.size.X + e.size.Z) / 4 then
			hit(ctx, e, ctx.power)
		end
	end
	imprint(ctx,ctx.origin + ctx.dir * stop)
end

function F.chain(ctx)
	local hitSet, from = {}, ctx.origin
	local first = nearestFoes(ctx.aim, 25, 1)[1]
	local target = first
	for _ = 1, 4 do
		if not target then
			break
		end
		bolt(ctx, from, target.root.Position, ctx.color)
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
		bolt(ctx, ctx.origin, ctx.aim, ctx.color)
		imprint(ctx,ctx.aim)
	end
end

function F.cone(ctx)
	-- breath: everything in front of you, within reach
	fx("cone", ctx.origin, ctx.dir, ctx.color, ctx.school)
	for _, e in ipairs(Enemies.near(ctx.origin, 34)) do
		local rel = (e.root.Position - ctx.origin)
		if rel.Unit:Dot(ctx.dir) > 0.75 then
			hit(ctx, e, ctx.power)
		end
	end
	imprint(ctx,ctx.origin + ctx.dir * 24)
end

function F.nova(ctx)
	local p = ctx.root.Position - Vector3.new(0, 2.5, 0)
	ring(ctx, p, ctx.radius * 1.6, ctx.color, 0.5)
	burst(ctx, ctx.root.Position, ctx.radius * 0.6, ctx.color, 0.35)
	sparks(ctx, ctx.root.Position, ctx.color, 40)
	hitArea(ctx, ctx.root.Position, ctx.radius * 1.6, ctx.power)
end

function F.aura(ctx)
	imprint(ctx,ctx.root.Position)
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
	imprint(ctx,body.Position)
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
			burst(ctx, body.Position, 4, ctx.color)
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
					ring(ctx, body.Position - Vector3.new(0, 3.5, 0), 14, ctx.color, 0.4)
					hitArea(ctx, body.Position, 14, ctx.power)
				else
					bolt(ctx, body.Position, foe.root.Position, ctx.color)
					hit(ctx, foe, ctx.power)
				end
			end
		end
	end)
end
F.golem = F.spirit

function F.shield(ctx)
	imprint(ctx,ctx.root.Position)
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = ctx.player.Character
	Debris:AddItem(ff, 3 + ctx.spell.tier)
	sparks(ctx, ctx.root.Position, ctx.color, 30)
end

function F.regen(ctx)
	imprint(ctx,ctx.root.Position)
	local per = (6 + ctx.spell.tier * 5) * Levels.power(ctx.player:GetAttribute("Level"))
	sparks(ctx, ctx.root.Position, ctx.color, 30)
	for k = 1, 6 do
		task.delay(k * 0.8, function()
			local root, hum = Util.alive(ctx.player)
			if hum then
				hum.Health = math.min(hum.MaxHealth, hum.Health + per)
				sparks(ctx, root.Position, ctx.color, 8)
			end
		end)
	end
end

function F.empower(ctx)
	imprint(ctx,ctx.root.Position)
	ctx.player:SetAttribute("EmpoweredUntil", os.clock() + 8 + ctx.spell.tier * 2)
	burst(ctx, ctx.root.Position, 6, ctx.color, 0.6)
	sparks(ctx, ctx.root.Position, ctx.color, 40)
end

-- movement: the push is applied on the player's own machine, which owns their character
function F.dash(ctx)
	imprint(ctx,ctx.root.Position)
	Net.get("Move"):FireClient(ctx.player, "dash", ctx.dir)
	task.delay(0.3, function()
		local root = Util.alive(ctx.player)
		if root then
			hitArea(ctx, root.Position, 8, ctx.power)
			sparks(ctx, root.Position, ctx.color, 20)
		end
	end)
end
function F.leap(ctx)
	Net.get("Move"):FireClient(ctx.player, "leap", ctx.dir)
	task.delay(1, function()
		local root = Util.alive(ctx.player)
		if root then
			ring(ctx, root.Position - Vector3.new(0, 2.5, 0), 16, ctx.color)
			hitArea(ctx, root.Position, 16, ctx.power)
		end
	end)
end
function F.glide(ctx)
	imprint(ctx,ctx.root.Position)
	Net.get("Move"):FireClient(ctx.player, "glide", ctx.dir)
	sparks(ctx, ctx.root.Position, ctx.color, 20)
end

-- rune spells: a circle appears where you aim, then the magic happens there
function F.burst(ctx)
	runeCircle(ctx, ctx.aim, ctx.radius, ctx.color, 0.6)
	if ctx.school == "storm" then
		bolt(ctx, ctx.aim + Vector3.new(0, 80, 0), ctx.aim, ctx.color)
	end
	burst(ctx, ctx.aim, ctx.radius, ctx.color)
	sparks(ctx, ctx.aim, ctx.color, 30)
	hitArea(ctx, ctx.aim, ctx.radius, ctx.power)
	if ctx.school == "storm" then
		local from = ctx.aim
		for _, e in ipairs(nearestFoes(ctx.aim, 40, 3)) do
			bolt(ctx, from, e.root.Position, ctx.color)
			hit(ctx, e, ctx.power * 0.5)
			from = e.root.Position
		end
	end
end

function F.storm(ctx)
	runeCircle(ctx, ctx.aim, ctx.radius * 1.4, ctx.color, 3.5)
	for k = 1, 8 do
		task.delay(k * 0.35, function()
			local p = ctx.aim + Vector3.new(math.random(-1, 1) * ctx.radius, 0, math.random(-1, 1) * ctx.radius) * math.random()
			if ctx.school == "storm" then
				bolt(ctx, p + Vector3.new(0, 80, 0), p, ctx.color)
			else
				local rock = Util.ball(p + Vector3.new(0, 50, 0), 1.2, { Material = matFor(ctx.school), Color = ctx.color, CanCollide = false, CanQuery = false })
				TweenService:Create(rock, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = p }):Play()
				Debris:AddItem(rock, 0.32)
			end
			task.delay(0.3, function()
				burst(ctx, p, 5, ctx.color, 0.3)
				hitArea(ctx, p, 6, ctx.power)
			end)
		end)
	end
end

function F.field(ctx)
	imprint(ctx,ctx.aim)
	local r = ctx.radius * 1.3
	local zone = Util.cylinder(ctx.aim + Vector3.new(0, 0.1, 0), 0.4, r, { Material = matFor(ctx.school), Color = ctx.color, Transparency = 0.45, CanCollide = false, CanQuery = false })
	sparks(ctx, ctx.aim, ctx.color, 30)
	for k = 1, 12 do
		task.delay(k * 0.5, function()
			hitArea(ctx, ctx.aim, r, ctx.power * 0.6)
		end)
	end
	TweenService:Create(zone, TweenInfo.new(6.5, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	Debris:AddItem(zone, 6.6)
end

local function wall(ctx, along)
	imprint(ctx,ctx.aim)
	local flat = horizontal(ctx.dir)
	local axis = along and flat or flat:Cross(Vector3.yAxis)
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
	runeCircle(ctx, ctx.aim, r, ctx.color, 3)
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
		burst(ctx, ctx.aim, r, ctx.color, 0.5)
		hitArea(ctx, ctx.aim, r, ctx.power)
	end)
end

function F.comet(ctx)
	runeCircle(ctx, ctx.aim, ctx.radius * 1.4, ctx.color, 1.2)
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
		burst(ctx, ctx.aim, ctx.radius * 1.4, ctx.color, 0.7)
		ring(ctx, ctx.aim, ctx.radius * 2, ctx.color, 0.7)
		sparks(ctx, ctx.aim, ctx.color, 70)
		hitArea(ctx, ctx.aim, ctx.radius * 1.4, ctx.power)
	end)
end

function F.spikes(ctx)
	local flat = horizontal(ctx.dir)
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
		if not st or not root or not finite(aim) or type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 5 then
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
		lastCast[player] = lastCast[player] or {}
		local previous = lastCast[player][i]
		local now = os.clock()
		if previous and now - previous < Book.cooldown(i, rank) * 0.9 then
			return
		end
		lastCast[player][i] = now
		if typeof(origin) ~= "Vector3" or (origin - root.Position).Magnitude > 9 then
			origin = root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 2
		end
		if (aim - root.Position).Magnitude > 160 then
			aim = root.Position + (aim - root.Position).Unit * 160
		end
		local dir = aim - origin
		dir = dir.Magnitude > 0.1 and dir.Unit or root.CFrame.LookVector
		local power = Book.power(i, rank) * require(ReplicatedStorage.Shared:WaitForChild("Levels")).power(player:GetAttribute("Level") or 1)
		if (player:GetAttribute("EmpoweredUntil") or 0) > now then
			power = power * 1.5
		end
		local ctx = { rank = rank, player = player, root = root, spell = spell, school = spell.school, form = spell.form, color = spell.color,
			power = power, radius = spell.radius * (1 + 0.08 * (rank - 1)), aim = aim, origin = origin, dir = dir }
		fx("cue",origin,"cast",i)
		local fn = F[spell.form] or F.bolt
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn("[Wizard Meadow] spell " .. spell.name .. " failed: " .. tostring(err))
		end
	end)
end

return Spells
