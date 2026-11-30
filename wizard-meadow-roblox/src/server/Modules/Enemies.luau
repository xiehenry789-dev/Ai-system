-- Monsters: imps that lob fire, slimes that lunge, wolves that hunt in packs, and the Hollow King.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Models = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Models"))
-- which of the browser game's monsters each Roblox monster wears
local MESH = { imp = "imp", slime = "greenslime", wolf = "frostwolf", king = "boss" }

local Enemies = { all = {}, onKilled = nil }
local C = Color3.fromRGB
local M = Enum.Material
local folder = Util.folder("Enemies", workspace)

-- body parts are welded to an invisible root that a Humanoid walks around
local function body(model, root, size, offset, props)
	props = props or {}
	props.Size = size
	props.CFrame = root.CFrame * CFrame.new(offset)
	props.Anchored = false
	props.CanCollide = false
	props.Massless = true
	props.Parent = model
	local p = Util.part(props)
	Util.weld(root, p)
	return p
end

local builders = {}
function builders.imp(model, root)
	local red = C(196, 64, 40)
	body(model, root, Vector3.new(2.6, 2.6, 2.6), Vector3.new(0, 0, 0), { Shape = Enum.PartType.Ball, Color = red, Material = M.SmoothPlastic })
	local head = body(model, root, Vector3.new(2, 2, 2), Vector3.new(0, 2, -0.2), { Shape = Enum.PartType.Ball, Color = red, Material = M.SmoothPlastic })
	for _, sx in ipairs({ -1, 1 }) do
		body(model, root, Vector3.new(0.4, 1.2, 0.4), Vector3.new(sx * 0.6, 3.2, -0.2), { Color = C(40, 30, 28) })
		body(model, root, Vector3.new(0.4, 0.4, 0.2), Vector3.new(sx * 0.4, 2.2, -1.05), { Color = C(255, 220, 90), Material = M.Neon })
		body(model, root, Vector3.new(0.2, 1.6, 2.2), Vector3.new(sx * 1.6, 0.6, 0.6), { Color = C(120, 36, 30) })
		body(model, root, Vector3.new(0.5, 1.4, 0.5), Vector3.new(sx * 0.6, -1.6, 0), { Color = C(140, 44, 30) })
	end
	return head, 1.6
end
function builders.slime(model, root)
	local g = C(100, 190, 80)
	body(model, root, Vector3.new(4.4, 3.4, 4.4), Vector3.new(0, 0, 0), { Shape = Enum.PartType.Ball, Color = g, Material = M.Glass, Transparency = 0.25 })
	body(model, root, Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, -0.2, 0), { Shape = Enum.PartType.Ball, Color = C(60, 120, 50), Material = M.SmoothPlastic })
	for _, sx in ipairs({ -1, 1 }) do
		body(model, root, Vector3.new(0.6, 0.8, 0.3), Vector3.new(sx * 0.8, 0.6, -2), { Color = C(20, 30, 20) })
	end
	return root, 0.6
end
function builders.wolf(model, root)
	local fur = C(92, 96, 108)
	body(model, root, Vector3.new(2.4, 2.4, 5), Vector3.new(0, 0, 0), { Color = fur, Material = M.Fabric })
	local head = body(model, root, Vector3.new(1.8, 1.8, 2.4), Vector3.new(0, 0.8, -3.2), { Color = fur, Material = M.Fabric })
	body(model, root, Vector3.new(1, 0.8, 1.2), Vector3.new(0, 0.4, -4.6), { Color = C(60, 62, 70), Material = M.Fabric })
	for _, sx in ipairs({ -1, 1 }) do
		body(model, root, Vector3.new(0.4, 0.4, 0.2), Vector3.new(sx * 0.45, 1.1, -4.4), { Color = C(255, 120, 60), Material = M.Neon })
		body(model, root, Vector3.new(0.5, 0.9, 0.3), Vector3.new(sx * 0.5, 2, -2.8), { Color = fur })
		for _, sz in ipairs({ -1, 1 }) do
			body(model, root, Vector3.new(0.6, 2.4, 0.6), Vector3.new(sx * 0.8, -2, sz * 1.8), { Color = C(70, 72, 82) })
		end
	end
	body(model, root, Vector3.new(0.6, 0.6, 3), Vector3.new(0, 0.6, 3.6), { Color = fur })
	return head, 2.4
end
function builders.king(model, root)
	local steel, dark, gold = C(58, 54, 70), C(28, 26, 36), C(217, 164, 65)
	body(model, root, Vector3.new(7, 7, 4), Vector3.new(0, 2, 0), { Color = steel, Material = M.Metal })
	body(model, root, Vector3.new(6, 4, 3.6), Vector3.new(0, -3, 0), { Color = dark, Material = M.Metal })
	body(model, root, Vector3.new(0.6, 4, 0.4), Vector3.new(0, 2, -2.1), { Color = C(180, 110, 255), Material = M.Neon })
	local head = body(model, root, Vector3.new(3.2, 3.6, 3.2), Vector3.new(0, 7.4, 0), { Color = dark, Material = M.Metal })
	for _, sx in ipairs({ -1, 1 }) do
		body(model, root, Vector3.new(1, 0.3, 0.2), Vector3.new(sx * 0.8, 7.6, -1.65), { Color = C(190, 120, 255), Material = M.Neon })
		body(model, root, Vector3.new(3, 2, 4), Vector3.new(sx * 5, 4.6, 0), { Color = steel, Material = M.Metal })
		body(model, root, Vector3.new(2, 7, 2), Vector3.new(sx * 5, 0, 0), { Color = steel, Material = M.Metal })
		body(model, root, Vector3.new(2.4, 7, 2.4), Vector3.new(sx * 1.8, -8, 0), { Color = dark, Material = M.Metal })
		-- a tattered cape
		body(model, root, Vector3.new(3, 10, 0.2), Vector3.new(sx * 1.6, -1, 2.3), { Color = C(58, 26, 74), Material = M.Fabric })
	end
	for k = 0, 8 do
		local a = k / 9 * math.pi * 2
		body(model, root, Vector3.new(0.4, k % 2 == 0 and 1.6 or 1, 0.4), Vector3.new(math.cos(a) * 1.3, 10, math.sin(a) * 1.3), { Color = gold, Material = M.Metal })
	end
	return head, 11
end

local function healthBar(e, height)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(e.cfg.boss and 220 or 90, e.cfg.boss and 22 or 16)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = e.cfg.boss and 200 or 80
	gui.Parent = e.root
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 0, 6)
	bg.Position = UDim2.fromOffset(0, 10)
	bg.BackgroundColor3 = C(30, 20, 20)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = C(200, 50, 40)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 10)
	name.BackgroundTransparency = 1
	name.Text = e.cfg.name
	name.TextColor3 = C(255, 240, 220)
	name.TextStrokeTransparency = 0.4
	name.Font = Enum.Font.Merriweather
	name.TextSize = 10
	name.Parent = gui
	e.bar = fill
	e.gui = gui
end

function Enemies.spawn(kind, pos, home)
	local cfg = Config.Enemies[kind]
	local model = Instance.new("Model")
	model.Name = cfg.name
	local hip = ({ imp = 2.2, slime = 0.4, wolf = 2.8, king = 9 })[kind]
	local rootSize = kind == "king" and Vector3.new(6, 6, 4) or Vector3.new(2, 2, 2)
	local root = Util.part({ Name = "HumanoidRootPart", Size = rootSize, Transparency = 1, Anchored = false, CanCollide = true,
		Position = pos + Vector3.new(0, hip + rootSize.Y / 2 + 1, 0), Parent = model })
	model.PrimaryPart = root
	local head, barH = builders[kind](model, root)
	-- the original monster rides on the root, feet on the ground, facing forward; the block body is its stand-in
	local name = MESH[kind]
	if name then
		local ground = root.Position.Y - rootSize.Y / 2 - hip
		local standIns = {}
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") and p ~= root then
				standIns[#standIns + 1] = p
			end
		end
		Util.mark("Monsters", name, CFrame.new(root.Position.X, ground, root.Position.Z) * CFrame.Angles(0, math.pi, 0), model, { weldTo = root, standIns = standIns })
		local size = Models.Sizes.Monsters and Models.Sizes.Monsters[name]
		if size then
			barH = ground + size.Y + 1.5 - root.Position.Y
		end
	end
	local hum = Instance.new("Humanoid")
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.HipHeight = hip
	hum.MaxHealth = cfg.hp
	hum.Health = cfg.hp
	hum.WalkSpeed = cfg.speed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model
	model.Parent = folder
	root:SetNetworkOwner(nil)
	local e = { kind = kind, cfg = cfg, model = model, root = root, hum = hum, head = head, home = home or pos, cd = 1, special = 4, summon = 18 }
	healthBar(e, barH)
	hum.HealthChanged:Connect(function(h)
		e.bar.Size = UDim2.fromScale(math.max(0, h / hum.MaxHealth), 1)
	end)
	hum.Died:Connect(function()
		Enemies.die(e)
	end)
	Enemies.all[model] = e
	return e
end

-- numbers that pop out of whatever you hit
local function damageNumber(pos, amount, color)
	local p = Util.part({ Size = Vector3.new(0.2, 0.2, 0.2), Position = pos, Transparency = 1, CanCollide = false, CanQuery = false })
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(60, 30)
	g.AlwaysOnTop = true
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = tostring(math.floor(amount + 0.5))
	t.TextColor3 = color or C(255, 230, 160)
	t.TextStrokeTransparency = 0.2
	t.Font = Enum.Font.Merriweather
	t.TextScaled = true
	t.Parent = g
	TweenService:Create(p, TweenInfo.new(0.9), { Position = pos + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(p, 1)
end

function Enemies.damage(e, amount, player, color)
	if e.dead then
		return
	end
	e.lastHit = player
	e.aggroOn = player
	if e.iced and e.frozenUntil and os.clock() < e.frozenUntil then
		amount = amount * 1.5
	end
	e.hum:TakeDamage(amount)
	damageNumber(e.root.Position + Vector3.new(math.random(-1, 1), 3, 0), amount, color)
end

function Enemies.freeze(e, seconds)
	e.frozenUntil = math.max(e.frozenUntil or 0, os.clock() + seconds)
	e.iced = true
	e.hum.WalkSpeed = 0
end

-- a short stop without the ice (stuns from storms, roots from vines)
function Enemies.hold(e, seconds)
	e.frozenUntil = math.max(e.frozenUntil or 0, os.clock() + seconds)
	e.hum.WalkSpeed = 0
end

-- damage over time: burning, poison
function Enemies.dot(e, perSecond, seconds, player, color)
	e.dots = e.dots or {}
	table.insert(e.dots, { dps = perSecond, left = seconds, player = player, color = color })
end

function Enemies.push(e, velocity)
	if not e.dead then
		e.root.AssemblyLinearVelocity = velocity
	end
end

-- every living enemy within r of pos
function Enemies.near(pos, r)
	local out = {}
	for _, e in pairs(Enemies.all) do
		if not e.dead and (e.root.Position - pos).Magnitude < r + e.root.Size.X / 2 then
			out[#out + 1] = e
		end
	end
	return out
end

function Enemies.die(e)
	if e.dead then
		return
	end
	e.dead = true
	Enemies.all[e.model] = nil
	if e.gui then
		e.gui:Destroy()
	end
	-- the body falls apart
	for _, d in ipairs(e.model:GetDescendants()) do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = true
			d.Massless = false
			d.AssemblyLinearVelocity = Vector3.new(math.random(-12, 12), math.random(8, 20), math.random(-12, 12))
		end
	end
	Debris:AddItem(e.model, 4)
	if Enemies.onKilled then
		Enemies.onKilled(e, e.lastHit)
	end
end

-- a ball of fire thrown at a player
local function throwFire(e, target, speed, dmg)
	local from = e.head.Position
	local ball = Util.ball(from, 0.8, { Material = M.Neon, Color = C(255, 120, 40), CanCollide = false, CanQuery = false })
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Parent = ball
	local dir = (target - from).Unit
	local t = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		t = t + dt
		local p = ball.Position + dir * speed * dt
		ball.Position = p
		for _, player in ipairs(Players:GetPlayers()) do
			local root, hum = Util.alive(player)
			if root and (root.Position - p).Magnitude < 3.5 then
				hum:TakeDamage(dmg)
				t = 99
			end
		end
		if t > 3 then
			conn:Disconnect()
			ball:Destroy()
		end
	end)
end

local function slam(e, radius, dmg)
	local pos = e.root.Position - Vector3.new(0, e.hum.HipHeight + 2, 0)
	local ring = Util.cylinder(pos, 0.6, 2, { Material = M.Neon, Color = C(180, 110, 255), CanCollide = false, CanQuery = false, Transparency = 0.2 })
	TweenService:Create(ring, TweenInfo.new(0.5), { Size = Vector3.new(0.6, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.6)
	for _, player in ipairs(Players:GetPlayers()) do
		local root, hum = Util.alive(player)
		if root and (root.Position - e.root.Position).Magnitude < radius then
			hum:TakeDamage(dmg)
			root.AssemblyLinearVelocity = (root.Position - e.root.Position).Unit * 60 + Vector3.new(0, 40, 0)
		end
	end
end

-- the thinking: find the nearest player in reach, chase, attack; wander home when there is nobody
local function think(e, dt)
	if e.dots then
		for k = #e.dots, 1, -1 do
			local d = e.dots[k]
			d.left = d.left - dt
			if not e.dead then
				e.lastHit = d.player
				e.hum:TakeDamage(d.dps * dt)
			end
			if d.left <= 0 then
				table.remove(e.dots, k)
			end
		end
		if e.dead then
			return
		end
	end
	if e.frozenUntil then
		if os.clock() < e.frozenUntil then
			return
		end
		e.frozenUntil = nil
		e.iced = false
		e.hum.WalkSpeed = e.cfg.speed
	end
	e.cd = e.cd - dt
	e.special = e.special - dt
	e.summon = e.summon - dt
	local best, bd, bhum
	for _, player in ipairs(Players:GetPlayers()) do
		local root, hum = Util.alive(player)
		if root then
			local d = (root.Position - e.root.Position).Magnitude
			if d < (e.aggroOn == player and e.cfg.aggro * 1.6 or e.cfg.aggro) and (not bd or d < bd) then
				best, bd, bhum = root, d, hum
			end
		end
	end
	local fromHome = (e.root.Position - e.home).Magnitude
	if not best or fromHome > 160 then
		e.aggroOn = nil
		if fromHome > 8 then
			e.hum:MoveTo(e.home)
		end
		if fromHome > 160 then
			e.hum.Health = e.hum.MaxHealth
		end
		return
	end
	local cfg = e.cfg
	if cfg.boss then
		if e.special <= 0 and bd < 30 then
			e.special = 5
			slam(e, 26, cfg.damage)
		elseif e.summon <= 0 then
			e.summon = 20
			for k = 1, 3 do
				local a = k / 3 * math.pi * 2
				Enemies.spawn("imp", e.root.Position + Vector3.new(math.cos(a) * 14, -8, math.sin(a) * 14), e.home)
			end
		elseif e.cd <= 0 and bd > 18 then
			e.cd = 2.4
			for k = -2, 2 do
				throwFire(e, best.Position + Vector3.new(k * 5, 0, 0), 70, 12)
			end
		end
	end
	if bd > cfg.range then
		e.hum:MoveTo(best.Position)
		if cfg.throws and e.cd <= 0 and bd < 40 and bd > 10 then
			e.cd = 2.2 + math.random()
			throwFire(e, best.Position, 60, 6)
		elseif cfg.lunges and e.cd <= 0 and bd < 16 then
			e.cd = 2.5
			e.root.AssemblyLinearVelocity = (best.Position - e.root.Position).Unit * 50 + Vector3.new(0, 30, 0)
		end
	elseif e.cd <= 0 then
		e.cd = cfg.boss and 1.8 or 1.2
		bhum:TakeDamage(cfg.damage)
		e.hum:MoveTo(e.root.Position)
	end
end

-- camps refill a while after they are cleared
function Enemies.camp(kind, center, count, radius)
	local camp = { alive = {} }
	local function fill()
		for i = 1, count do
			local a = i / count * math.pi * 2
			local p = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
			camp.alive[#camp.alive + 1] = Enemies.spawn(kind, p, center)
		end
	end
	fill()
	task.spawn(function()
		while true do
			task.wait(5)
			local n = 0
			for _, e in ipairs(camp.alive) do
				if not e.dead then
					n = n + 1
				end
			end
			if n == 0 then
				local last = camp.alive[#camp.alive]
				if Enemies.onCampCleared and last and last.lastHit then
					Enemies.onCampCleared(kind, last.lastHit)
				end
				task.wait(kind == "king" and 240 or 60)
				camp.alive = {}
				fill()
			end
		end
	end)
	return camp
end

function Enemies.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < 0.15 then
			return
		end
		for _, e in pairs(Enemies.all) do
			if not e.dead then
				think(e, acc)
			end
		end
		acc = 0
	end)
end

return Enemies
