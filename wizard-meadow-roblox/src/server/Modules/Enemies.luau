-- Monsters: every kind from Config.Enemies, each wearing its model from the browser game, and
-- the three Wardens. A Humanoid on an invisible root does the walking; the original model rides
-- on it (see client/Modules/Looks); a plain block body underneath stands in until it appears.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Models = require(ReplicatedStorage.Shared:WaitForChild("Models"))
local Ground = require(ReplicatedStorage.Shared:WaitForChild("Ground"))
local Atlas = require(ReplicatedStorage.Shared:WaitForChild("Atlas"))
local Levels = require(ReplicatedStorage.Shared:WaitForChild("Levels"))

local Enemies = { all = {}, onKilled = nil, onCampCleared = nil, onGuardianDefeated = nil }
local C = Color3.fromRGB
local M = Enum.Material
local folder = Util.folder("Enemies", workspace)

local function direction(v)
	return v.Magnitude > 0.001 and v.Unit or Vector3.zAxis
end

local function meshSize(mesh)
	local s = Models.Sizes.Monsters and Models.Sizes.Monsters[mesh]
	return s or Vector3.new(4, 4, 4)
end

-- a plain stand-in body the shape of the original, with two glowing eyes
local function standInBody(model, root, size, color)
	local body = Util.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * math.max(1, math.min(size.X, size.Z, size.Y) * 0.8), CFrame = root.CFrame,
		Material = M.SmoothPlastic, Color = color, Anchored = false, CanCollide = false, Massless = true, Parent = model })
	Util.weld(root, body)
	for _, sx in ipairs({ -1, 1 }) do
		local eye = Util.part({ Size = Vector3.new(0.4, 0.4, 0.2), CFrame = root.CFrame * CFrame.new(sx * 0.4, size.Y * 0.2, -body.Size.Z / 2), Material = M.Neon, Color = C(255, 220, 90),
			Anchored = false, CanCollide = false, Massless = true, Parent = model })
		Util.weld(root, eye)
	end
	return body
end

local function healthBar(e, height)
	local big = e.cfg.boss or e.guardian
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(big and 240 or 90, big and 24 or 16)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = big and 220 or 80
	gui.Parent = e.root
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 0, big and 8 or 6)
	bg.Position = UDim2.new(0, 0, 1, big and -8 or -6)
	bg.BackgroundColor3 = C(30, 20, 20)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = big and C(200, 120, 255) or C(200, 50, 40)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, big and 14 or 10)
	name.BackgroundTransparency = 1
	name.Name = "Title"
	name.Text = "Lv " .. e.level .. "  " .. e.cfg.name
	name.TextColor3 = C(255, 240, 220)
	name.TextStrokeTransparency = 0.4
	name.Font = Enum.Font.Merriweather
	name.TextSize = big and 14 or 10
	name.Parent = gui
	e.bar = fill
	e.gui = gui
end

-- spawn one monster; cfg can be a kind name or a guardian definition. level: 1-1000 (its health,
-- damage and what it is worth all follow it); if not given, the level of the realm it stands in
local function identify(e)
	local seed=e.cfg.signature
	if not seed then
		seed=73
		for j=1,#e.cfg.name do seed=73+(seed*31+string.byte(e.cfg.name,j))%1000003 end
	end
	e.pattern=seed
	local tint=Color3.fromRGB(70+seed*67%185,80+seed*43%175,88+seed*97%167)
	e.tint=tint
	e.model:SetAttribute("Signature",seed)
	e.model:SetAttribute("BodySize",e.size)
	e.model:SetAttribute("Species",e.kind)
	e.model:SetAttribute("Elite",not not (e.cfg.boss or e.guardian))
	e.model:SetAttribute("Flying",e.hover>0)
	e.model:SetAttribute("Aura",tint)
	e.model:SetAttribute("HideColor",e.cfg.color or tint)
end

function Enemies.spawn(kind, pos, home, guardian, level, variant)
	local cfg = variant or guardian or Config.Enemies[kind]
	if not level then
		local ri = Ground.realmAt(pos.X, pos.Z) or 1
		level = (ri == 1 and Atlas.levelAt(pos.X, pos.Z)) or Levels.inBand(ri, 0.3)
	end
	level = math.clamp(math.floor(level), 1, 1200)
	local mul = Levels.power(level)
	local scale = guardian and guardian.scale or 1
	local size = meshSize(cfg.mesh) * scale
	local model = Instance.new("Model")
	-- with streaming, a monster arrives on a player's screen all at once, never in pieces
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Name = cfg.name
	local rootY = math.clamp(size.Y * 0.35, 2, 10)
	local hover = (cfg.fly or 0)
	local hip = math.max(0.3, size.Y / 2 - rootY / 2) + hover
	local root = Util.part({ Name = "HumanoidRootPart", Size = Vector3.one * rootY, Transparency = 1, Anchored = false, CanCollide = true,
		Position = pos + Vector3.new(0, hip + rootY / 2 + 1, 0), Parent = model })
	model.PrimaryPart = root
	local body = standInBody(model, root, size, cfg.color or C(150, 150, 150))
	local hum = Instance.new("Humanoid")
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.HipHeight = hip
	hum.MaxHealth = cfg.hp * mul
	hum.Health = cfg.hp * mul
	hum.WalkSpeed = cfg.speed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	for _, state in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Swimming }) do
		hum:SetStateEnabled(state, false)
	end
	hum.Parent = model
	model.Parent = folder
	root:SetNetworkOwner(nil)
	model:SetAttribute("Level", level)
	local e = { kind = kind, cfg = cfg, guardian = guardian, model = model, level = level, damage = cfg.damage * mul, root = root, hum = hum, head = body, home = home or pos, size = size,
		cd = 1 + math.random(), special = 4, summon = 15, hover = hover }
	-- the original monster, centred on the root, feet down
	local standIns = {}
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			standIns[#standIns + 1] = p
		end
	end
	identify(e)
	Util.mark("Monsters", cfg.mesh, root.CFrame * CFrame.new(0, -size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0), model, { weldTo = root, scale = scale, standIns = standIns })
	healthBar(e, size.Y / 2 + 1.5)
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
-- a monster turns on a player: a "!" over its head on everyone's screen
function Enemies.provoke(e, player)
	if e.dead or e.aggroOn == player then
		return
	end
	local fresh = e.aggroOn == nil
	e.aggroOn = player
	if e.guardian or e.cfg.boss then e.model:SetAttribute("Engaged",true) end
	if fresh then
		Net.get("FX"):FireAllClients("alert", e.model, e.root.Position + Vector3.new(0, e.size.Y / 2 + 3, 0))
	end
end

function Enemies.damage(e, amount, player, color)
	if e.dead or e.hum.Health <= 0 then return false end
	if e.filterDamage then
		amount = e.filterDamage(player, amount)
		if not amount or amount <= 0 then return false end
	end
	e.lastHit = player
	if player then
		e.helpers = e.helpers or {}
		e.helpers[player] = os.clock()
		if e.camp then
			e.camp.helpers = e.camp.helpers or {}
			e.camp.helpers[player] = os.clock()
		end
		-- hit one and it comes for you, and so does the rest of its camp
		Enemies.provoke(e, player)
		if e.camp then
			for _, mate in ipairs(e.camp.alive) do
				if mate ~= e and not mate.dead and not mate.aggroOn and (mate.root.Position - e.root.Position).Magnitude < 120 then
					Enemies.provoke(mate, player)
				end
			end
		end
	end
	if e.iced and e.frozenUntil and os.clock() < e.frozenUntil then
		amount = amount * 1.5
	end
	e.hum:TakeDamage(amount)
	-- every player's game flashes the monster, knocks it about a little and shows the number
	Net.get("FX"):FireAllClients("hit", e.model, e.root.Position + Vector3.new(0, e.size.Y / 2, 0), amount, color, e.hum.Health <= 0)
	return true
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

-- every living monster within r of pos
function Enemies.near(pos, r)
	local out = {}
	for _, e in pairs(Enemies.all) do
		if not e.dead and (e.root.Position - pos).Magnitude < r + e.root.Size.X / 2 + (e.size.X + e.size.Z) / 4 then
			out[#out + 1] = e
		end
	end
	return out
end

-- a summoner's helpers go when it does (quietly: no rewards for them)
function Enemies.removeAdds(e)
	for model, a in pairs(Enemies.all) do
		if a.summoner == e and not a.dead then
			a.dead = true
			Enemies.all[model] = nil
			model:Destroy()
		end
	end
end

function Enemies.die(e)
	if e.dead then
		return
	end
	task.delay(4, function()
		Enemies.removeAdds(e)
	end)
	e.dead = true
	Net.get("FX"):FireAllClients("cue",e.root.Position,"fall",e.pattern,e.model:GetAttribute("Elite"))
	Enemies.all[e.model] = nil
	if e.gui then
		e.gui:Destroy()
	end
	-- it topples; the original model stays with it rather than sinking out of the world
	-- it stops where it stands; each player's game shows it keel over and fade (MonsterRig)
	e.hum.WalkSpeed = 0
	e.root.AssemblyLinearVelocity = Vector3.new(0, 4, 0)
	Debris:AddItem(e.model, 3)
	if e.onDefeat then
		e.onDefeat(e)
		return
	end
	if e.camp and e.lastHit then
		e.camp.finisher = e.lastHit
	end
	if Enemies.onKilled then
		Enemies.onKilled(e, e.lastHit)
	end
	if e.guardian and Enemies.onGuardianDefeated and e.lastHit then
		Enemies.onGuardianDefeated(e.guardian, e.root.Position)
	end
end

-- Event creatures only target and hit players currently in that event.
local function targetOf(e, player)
	if e.eligible and not e.eligible(player) then return nil end
	return Util.alive(player)
end

-- ── attacks ──
local function strike(e,hum,amount)
	if not Util.hurt(hum,amount) then return false end
	local player=hum.Parent and Players:GetPlayerFromCharacter(hum.Parent)
	local root=hum.Parent and hum.Parent:FindFirstChild("HumanoidRootPart")
	if player and root then
		Net.get("FX"):FireClient(player,"cue",root.Position,"strike",e.pattern,e.model:GetAttribute("Elite"))
	end
	return true
end
Enemies.strike=strike
local function hurtPlayersNear(e, pos, r, dmg)
	for _, player in ipairs(Players:GetPlayers()) do
		local root, hum = targetOf(e, player)
		if root and (root.Position - pos).Magnitude < r then
			strike(e, hum, dmg)
		end
	end
end

-- something thrown at a player: a fireball, an arrow, a wisp's bolt, a banshee's scream
local function shoot(e, target, speed, dmg, color, size)
	local from = e.root.Position + Vector3.new(0, e.size.Y * 0.2, 0)
	local ball = Util.ball(from, size or 0.6, { Material = M.Neon, Color = color, CanCollide = false, CanQuery = false })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Parent = ball
	local dir = direction(target - from)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local skip = { folder }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then skip[#skip + 1] = pl.Character end
	end
	params.FilterDescendantsInstances = skip
	local t = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if e.dead then
			conn:Disconnect()
			ball:Destroy()
			return
		end
		t = t + dt
		local origin = ball.Position
		local step = dir * speed * dt
		local obstacle = workspace:Raycast(origin, step, params)
		if obstacle then step = obstacle.Position - origin end
		ball.Position = origin + step
		local length2, nearest, targetHumanoid = step:Dot(step), math.huge, nil
		for _, player in ipairs(Players:GetPlayers()) do
			local root, hum = targetOf(e, player)
			if root then
				local delta = root.Position - origin
				local u = math.clamp(delta:Dot(step) / math.max(length2, 0.00001), 0, 1)
				if (delta - step * u).Magnitude < 3.5 and u < nearest then
					nearest, targetHumanoid = u, hum
				end
			end
		end
		if targetHumanoid then strike(e, targetHumanoid, dmg) end
		if targetHumanoid or obstacle then t = 99 end
		if t > 3 then
			conn:Disconnect()
			ball:Destroy()
		end
	end)
end

local function slam(e, radius, dmg, color)
	local pos = e.root.Position - Vector3.new(0, e.hum.HipHeight + e.root.Size.Y / 2, 0)
	local ring = Util.cylinder(pos, 0.6, 2, { Material = M.Neon, Color = color or C(200, 180, 140), CanCollide = false, CanQuery = false, Transparency = 0.2 })
	TweenService:Create(ring, TweenInfo.new(0.5), { Size = Vector3.new(0.6, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.6)
	for _, player in ipairs(Players:GetPlayers()) do
		local root, hum = targetOf(e, player)
		if root and (root.Position - e.root.Position).Magnitude < radius then
			if strike(e, hum, dmg) then
				-- the player's own game moves their character, so the knock goes through it
				Net.get("Move"):FireClient(player, "knock", direction(root.Position - e.root.Position) * 50 + Vector3.new(0, 35, 0))
			end
		end
	end
end

local function countAdds(e)
	local n = 0
	for _, a in pairs(Enemies.all) do
		if a.summoner == e and not a.dead then
			n = n + 1
		end
	end
	return n
end

-- a Warden's (or the King's) special moves
local SPECIALS = {}
local act -- (below)
-- Telegraph a distinct footprint before resolving a single dodgeable hit.
local function patternAttack(e,target)
	local seed=e.pattern
	local shape=seed%6
	local reach=5+math.floor(seed/6)%4
	local count=3+math.floor(seed/24)%3
	local yaw=seed*0.79
	local origin=target.Position
	local radius=shape==0 and 3.8 or 2.8
	local points={}
	local delayTime=0.95+seed%4*0.12
	for j=1,count do
		local a=yaw+j*2*math.pi/count
		local x,z=math.sin(a)*reach,math.cos(a)*reach
		local f=j-(count+1)/2
		if shape==0 then x,z=f*4,0
		elseif shape==1 then x,z=0,f*4
		elseif shape==2 then x,z=f*4,f*3
		elseif shape==3 then x,z=f*4,-f*3
		elseif shape==4 then x,z=f*4,math.abs(f)*4 end
		local q=origin+Vector3.new(x*math.cos(yaw)-z*math.sin(yaw),0,x*math.sin(yaw)+z*math.cos(yaw))
		local pos=Vector3.new(q.X,Ground.h(q.X,q.Z)+0.4,q.Z)
		table.insert(points,pos)
		local ring=Util.cylinder(pos,0.35,radius,{Name="Warning",Color=e.tint,Material=Enum.Material.Neon,Transparency=0.35,CanCollide=false,CanTouch=false,CanQuery=false})
		Debris:AddItem(ring,delayTime+0.15)
		TweenService:Create(ring,TweenInfo.new(delayTime),{Color=Color3.fromRGB(255,63,35),Transparency=0.05}):Play()
	end
	task.delay(delayTime,function()
		if e.dead or not e.root.Parent then return end
		for _,q in ipairs(points) do
			Net.get("FX"):FireAllClients("burst",q,4,e.tint,"arcane")
		end
		for _,p in ipairs(Players:GetPlayers()) do
			local root,hum=targetOf(e,p)
			if root then
				for _,q in ipairs(points) do
					local d=root.Position-q
					if math.abs(d.Y)<6 and d.X*d.X+d.Z*d.Z<radius*radius then
						strike(e, hum,e.damage*0.65)
						break
					end
				end
			end
		end
	end)
end

function SPECIALS.charge(e, target)
	local dir = (target.Position - e.root.Position) * Vector3.new(1, 0, 1)
	if dir.Magnitude > 1 then
		e.root.AssemblyLinearVelocity = dir.Unit * 90 + Vector3.new(0, 10, 0)
		task.delay(0.5, function()
			if not e.dead then
				slam(e, 12 * (e.guardian and e.guardian.scale or 1) / 2, e.damage, e.cfg.color)
			end
		end)
	end
end
function SPECIALS.nova(e)
	slam(e, 30, e.damage, e.cfg.color)
end
function SPECIALS.rain(e, target)
	for k = 1, 8 do
		task.delay(k * 0.2, function()
			if e.dead or not target.Parent then return end
			local p = target.Position + Vector3.new(math.random(-14, 14), 0, math.random(-14, 14))
			local rock = Util.ball(p + Vector3.new(0, 60, 0), 1, { Material = M.SmoothPlastic, Color = e.cfg.color, CanCollide = false, CanQuery = false })
			local tw = TweenService:Create(rock, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = p })
			tw:Play()
			tw.Completed:Connect(function()
				rock:Destroy()
				if not e.dead then hurtPlayersNear(e, p, 6, e.damage * 0.6) end
			end)
		end)
	end
end
function SPECIALS.pools(e, target)
	local p = target.Position - Vector3.new(0, 2.5, 0)
	local pool = Util.cylinder(p, 0.3, 9, { Material = M.Neon, Color = C(120, 220, 60), Transparency = 0.5, CanCollide = false, CanQuery = false })
	for k = 1, 10 do
		task.delay(k * 0.5, function()
			if not e.dead then hurtPlayersNear(e, p, 9, e.damage * 0.25) end
		end)
	end
	TweenService:Create(pool, TweenInfo.new(5.5), { Transparency = 1 }):Play()
	Debris:AddItem(pool, 5.6)
end
function SPECIALS.summon(e)
	if countAdds(e) >= 4 then
		return
	end
	local adds = e.guardian and e.guardian.adds or { "wolf", "wolf", "wolf" }
	for k, kind in ipairs(adds) do
		local a = k / #adds * math.pi * 2
		local add = Enemies.spawn(kind, e.root.Position + Vector3.new(math.cos(a) * 14, -e.hum.HipHeight, math.sin(a) * 14), e.home, nil, math.max(1, e.level - 5))
		add.summoner = e
		if e.aggroOn then
			Enemies.provoke(add, e.aggroOn)
		end
	end
end

-- ── the great foes' moves: each is marked on the ground first, so you can roll through or get out ──
local function telegraph(pos, radius, delay, color, burst)
	local ground = Vector3.new(pos.X, pos.Y, pos.Z)
	local edge = Util.cylinder(ground - Vector3.new(0, 0.15, 0), 0.2, radius, { Material = M.Neon, Color = color, Transparency = 0.78, CanCollide = false, CanQuery = false, CastShadow = false })
	local fill = Util.cylinder(ground - Vector3.new(0, 0.1, 0), 0.25, 0.3, { Material = M.Neon, Color = color, Transparency = 0.45, CanCollide = false, CanQuery = false, CastShadow = false })
	TweenService:Create(fill, TweenInfo.new(delay, Enum.EasingStyle.Linear), { Size = Vector3.new(0.25, radius * 2, radius * 2) }):Play()
	task.delay(delay, function()
		edge:Destroy()
		fill:Destroy()
		local flash = Util.ball(ground + Vector3.new(0, 1, 0), radius * 0.4, { Material = M.Neon, Color = color, Transparency = 0.2, CanCollide = false, CanQuery = false, CastShadow = false })
		TweenService:Create(flash, TweenInfo.new(0.35), { Size = Vector3.one * radius * 2.2, Transparency = 1 }):Play()
		Debris:AddItem(flash, 0.4)
		Net.get("FX"):FireAllClients("boom", ground, radius)
		burst()
	end)
end
local function floorAt(p)
	local g = Ground.h(p.X, p.Z)
	return Vector3.new(p.X, (math.abs(g - p.Y) < 30) and g or p.Y - 2.5, p.Z)
end
-- circles that fill under you and around you, then burst
function SPECIALS.marks(e, target)
	local n = e.phase2 and 7 or 4
	for k = 1, n do
		local off = k == 1 and Vector3.zero or Vector3.new(math.random(-22, 22), 0, math.random(-22, 22))
		local p = floorAt(target.Position + off)
		task.delay((k - 1) * 0.12, function()
			telegraph(p, 9, 1.15, e.cfg.color, function()
				if not e.dead then hurtPlayersNear(e, p, 9, e.damage * 0.85) end
			end)
		end)
	end
end
-- a ring all round it: roll through it as it bursts, or be well clear
function SPECIALS.sweep(e)
	local r = 18 + (e.size.X + e.size.Z) / 4
	local p = floorAt(e.root.Position)
	act(e, "wind")
	telegraph(p, r, 0.95, e.cfg.color, function()
		if not e.dead then
			act(e, "slam")
			slam(e, r, e.damage * 1.1, e.cfg.color)
		end
	end)
end
-- a straight blast along the ground towards you
function SPECIALS.line(e, target)
	local from = floorAt(e.root.Position)
	local dir = ((target.Position - from) * Vector3.new(1, 0, 1))
	if dir.Magnitude < 1 then
		return
	end
	dir = dir.Unit
	local len, wide = 90, 12
	local cf = CFrame.lookAt(from + dir * len / 2, from + dir * len) + Vector3.new(0, 0.1, 0)
	local strip = Util.part({ Size = Vector3.new(wide, 0.25, len), CFrame = cf, Material = M.Neon, Color = e.cfg.color, Transparency = 0.7, CanCollide = false, CanQuery = false, CastShadow = false })
	act(e, "wind")
	task.delay(1.0, function()
		strip:Destroy()
		if e.dead then
			return
		end
		act(e, "slam")
		local beam = Util.part({ Size = Vector3.new(wide * 0.6, 6, len), CFrame = cf + Vector3.new(0, 3, 0), Material = M.Neon, Color = e.cfg.color, Transparency = 0.15, CanCollide = false, CanQuery = false, CastShadow = false })
		TweenService:Create(beam, TweenInfo.new(0.4), { Transparency = 1, Size = Vector3.new(wide * 1.1, 10, len) }):Play()
		Debris:AddItem(beam, 0.45)
		for _, player in ipairs(Players:GetPlayers()) do
			local root, hum = targetOf(e, player)
			if root then
				local rel = cf:PointToObjectSpace(root.Position)
				if math.abs(rel.X) < wide / 2 + 1.5 and math.abs(rel.Z) < len / 2 and rel.Y < 14 then
					strike(e, hum, e.damage * 1.2)
				end
			end
		end
	end)
end
Enemies.SPECIALS = SPECIALS

-- the thinking: find the nearest player in reach, chase, attack in its own way; go home when there is nobody
-- tell every player's game a monster is attacking, so it can swing, slam or spit (see client MonsterRig)
act = function(e, name)
	e.model:SetAttribute("Act", name)
	e.model:SetAttribute("ActN", (e.model:GetAttribute("ActN") or 0) + 1)
end

local function think(e, dt)
	if e.dots then
		for k = #e.dots, 1, -1 do
			local d = e.dots[k]
			local tickTime = math.min(dt, d.left)
			d.left = d.left - dt
			if not e.dead and e.hum.Health > 0 then
				local damage = d.dps * tickTime
				if e.filterDamage then damage = e.filterDamage(d.player, damage, true) end
				if damage and damage > 0 then
					e.lastHit = d.player
					e.hum:TakeDamage(damage)
				end
			end
			if d.left <= 0 then
				table.remove(e.dots, k)
			end
		end
		if e.dead or e.hum.Health <= 0 then
			return
		end
	end
	if e.scripted then return end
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
	local cfg = e.cfg
	-- monsters mind their own business until you hit one or walk right up to it; once they are
	-- after you they chase a long way, and give up and go home if you get far enough away
	local notice = math.max(22, (e.size.X + e.size.Z) / 2 + 16) + ((cfg.boss or e.guardian) and 20 or 0)
	local chase = math.max(cfg.aggro * 1.4, 90)
	if e.aggroOn then
		local root = targetOf(e, e.aggroOn)
		if not root or (root.Position - e.root.Position).Magnitude > chase then
			e.aggroOn = nil
			if e.guardian or cfg.boss then e.model:SetAttribute("Engaged",nil) end
		end
	end
	if not e.aggroOn then
		for _, player in ipairs(Players:GetPlayers()) do
			local root = targetOf(e, player)
			if root and (root.Position - e.root.Position).Magnitude < notice then
				Enemies.provoke(e, player)
				break
			end
		end
	end
	local best, bd, bhum
	if e.aggroOn then
		best, bhum = targetOf(e, e.aggroOn)
		bd = best and (best.Position - e.root.Position).Magnitude
	end
	local fromHome = (e.root.Position - e.home).Magnitude
	if not best or fromHome > 220 then
		e.winding, e.aggroOn = nil, nil
		if fromHome>220 then e.model:SetAttribute("Engaged",nil) end
		if fromHome > 220 then
			e.hum.Health = e.hum.MaxHealth
			e.helpers, e.dots, e.lastHit = nil, nil, nil
		end
		if fromHome > 14 then
			e.hum:MoveTo(e.home)
		elseif (e.wanderAt or 0) < os.clock() then
			-- idle: amble about the camp
			e.wanderAt = os.clock() + 4 + math.random() * 6
			local a, r = math.random() * math.pi * 2, 4 + math.random() * 10
			local p = e.home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			e.hum.WalkSpeed = cfg.speed * 0.35
			e.hum:MoveTo(Vector3.new(p.X, Ground.h(p.X, p.Z), p.Z))
		end
		return
	end
	e.hum.WalkSpeed = cfg.speed
	-- bosses and Wardens: a special move every few seconds
	if e.special<=0 and (cfg.signature or (not e.onDefeat and not e.eligible)) and not e.useOriginal then
		e.special=5+e.pattern%5
		e.useOriginal=cfg.boss or e.guardian
		act(e,"special")
		patternAttack(e,best)
	elseif (cfg.boss or e.guardian) and e.special <= 0 then
		e.useOriginal=false
		e.special = 4 + math.random() * 2
		local list = e.guardian and e.guardian.abilities or { "nova", "summon", "rain" }
		local move = list[math.random(1, #list)]
		act(e, "special")
		SPECIALS[move](e, best)
	end
	local reach = cfg.range + (e.size.X + e.size.Z) / 4
	local style = cfg.style
	-- flyers hover over you: what counts for them is how far away you are along the ground
	if (e.hover or 0) > 0 and style ~= "ranged" then
		local flat = (best.Position - e.root.Position) * Vector3.new(1, 0, 1)
		bd = flat.Magnitude
		if bd < reach + 4 and math.abs(best.Position.Y - e.root.Position.Y) < e.hover + 10 then
			bd = math.min(bd, reach)
		end
	end
	-- every attack has a wind-up you can see (and step out of): the monster rears back, crouches or
	-- raises its arms, then strikes
	local now = os.clock()
	local w = e.winding
	if w and w.target ~= best then
		e.winding, w = nil, nil
	end
	if w then
		if now < w.at then
			if w.kind ~= "shoot" then
				e.hum:MoveTo(e.root.Position)
			end
			return
		end
		e.winding = nil
		act(e, w.kind)
		if w.kind == "shoot" then
			shoot(e, best.Position, 70, e.damage, cfg.color, 0.5)
		elseif w.kind == "slam" then
			slam(e, reach + 6, e.damage, cfg.color)
		elseif w.kind == "lunge" then
			e.root.AssemblyLinearVelocity = direction(best.Position - e.root.Position) * 55 + Vector3.new(0, 25, 0)
			local target, h, victim = best, bhum, e.aggroOn
			task.delay(0.35, function()
				if not e.dead and not e.frozenUntil and target.Parent and targetOf(e, victim) == target and h.Health > 0 and (target.Position - e.root.Position).Magnitude < reach + 6 then
					strike(e, h, e.damage)
				end
			end)
		elseif bd <= reach + 4 then
			strike(e, bhum, e.damage)
		end
		return
	end
	local function windUp(kind, t, cooldown)
		e.cd = cooldown
		e.winding = { kind = kind, at = now + t, target = best }
		e.model:SetAttribute("WindT", t)
		e.model:SetAttribute("WindKind", kind)
		act(e, "wind")
	end
	local base = cfg.boss and 0.65 or (style == "tank" and 0.7 or style == "lunge" and 0.32 or style == "ranged" and 0.55 or 0.42)
	if style == "ranged" then
		-- keep a distance and shoot; fight back if cornered
		if bd > cfg.range then
			e.hum:MoveTo(best.Position)
		elseif bd < 10 then
			e.hum:MoveTo(e.root.Position + direction(e.root.Position - best.Position) * 12)
		else
			e.hum:MoveTo(e.root.Position)
		end
		if e.cd <= 0 and bd < cfg.range + 10 then
			windUp("shoot", base, 2 + math.random())
		end
		return
	end
	if bd > reach then
		e.hum:MoveTo(best.Position)
		if style == "lunge" and e.cd <= 0 and bd < reach + 12 then
			windUp("lunge", base, 2.4)
		end
	elseif e.cd <= 0 then
		if style == "tank" and math.random() < 0.35 then
			windUp("slam", base + 0.25, 3)
		else
			windUp("strike", base, cfg.boss and 1.8 or 1.3)
		end
		e.hum:MoveTo(e.root.Position)
	end
end

-- camps refill a while after they are cleared
-- a camp: its crew stands round the centre. Camps sleep until a player comes near (so the whole
-- world's camps do not all run at once), refill a while after they are cleared, and go back to
-- sleep when everyone has left. opts.crew: a list of kinds (else `count` of `kind`); opts.name.
local WAKE, SLEEP = 520, 760
local function playerNear(pos, r)
	for _, p in ipairs(Players:GetPlayers()) do
		local root = Util.alive(p)
		if root and (root.Position - pos).Magnitude < r then
			return true
		end
	end
	return false
end
function Enemies.camp(kind, center, count, radius, opts)
	opts = opts or {}
	local crew = opts.crew
	if not crew then
		crew = {}
		for i = 1, count do
			crew[i] = kind
		end
	end
	local camp = { level = opts.level or 1, practice = opts.practice, alive = {}, kind = kind, center = center, name = opts.name, crew = crew, awake = false }
	local function fill()
		if Enemies.ensureGround then
			Enemies.ensureGround(center)
		end
		for i, k in ipairs(crew) do
			if Config.Enemies[k] then
				local a = i / #crew * math.pi * 2
				local p = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
				p = Vector3.new(p.X, Ground.h(p.X, p.Z), p.Z)
				local leader = i == 1 and not opts.solo and not opts.practice
				local m = Enemies.spawn(k, p, center, nil, opts.level and (opts.level + (leader and Config.LeaderBonus or 0)))
				m.camp = camp
				camp.alive[#camp.alive + 1] = m
			end
		end
	end
	local function clear()
		for _, e in ipairs(camp.alive) do
			if not e.dead and e.model then
				Enemies.removeAdds(e)
				Enemies.all[e.model] = nil
				e.dead = true
				e.model:Destroy()
			end
		end
		camp.alive = {}
	end
	task.spawn(function()
		while true do
			task.wait(2 + math.random())
			if not camp.awake then
				if playerNear(center, WAKE) then
					camp.awake = true
					camp.cleared = false
					camp.finisher, camp.helpers = nil, {}
					fill()
				end
			else
				local n = 0
				for _, e in ipairs(camp.alive) do
					if not e.dead then
						n = n + 1
					end
				end
				if n == 0 then
					camp.cleared = true
					if Enemies.onCampCleared and camp.finisher then
						Enemies.onCampCleared(camp, camp.finisher)
					end
					task.wait(opts.respawn or (kind == "king" and 240 or 75))
					camp.alive = {}
					camp.awake = false
				elseif not playerNear(center, SLEEP) then
					-- everyone has gone: the camp settles down again (wounds and all forgotten)
					clear()
					camp.awake = false
				end
			end
		end
	end)
	return camp
end

function Enemies.guardianLair(def, pos)
	task.spawn(function()
		while true do
			task.wait(3)
			if playerNear(pos, WAKE) then
				if Enemies.ensureGround then
					Enemies.ensureGround(pos)
				end
				local e = Enemies.spawn(def.id, pos, pos, def, def.level)
				while not e.dead do
					task.wait(2)
					if not playerNear(pos, SLEEP + 200) and not e.dead then
						-- nobody about: the guardian goes back to its lair, whole again
						Enemies.removeAdds(e)
						Enemies.all[e.model] = nil
						e.dead = true
						e.model:Destroy()
						e.reset = true
					end
				end
				if not e.reset then
					task.wait(300)
				end
			end
		end
	end)
end

function Enemies.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < 0.15 then
			return
		end
		for model, e in pairs(Enemies.all) do
			if not model.Parent or not e.root.Parent then
				-- fell out of the world or was removed: it no longer counts as alive
				e.dead = true
				Enemies.all[model] = nil
			elseif not e.dead then
				local ok, err = pcall(think, e, acc)
				if not ok then
					warn("[Wizard Meadow] monster " .. e.cfg.name .. ": " .. tostring(err))
				end
			end
		end
		acc = 0
	end)
end

return Enemies
