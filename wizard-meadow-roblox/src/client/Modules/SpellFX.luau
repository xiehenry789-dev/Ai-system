-- How spells look and feel, drawn on each player's own screen so they are smooth and instant:
-- glowing shots with trails and sparks that fly dead straight, explosions with a flash, a
-- shockwave, flying debris and a shake you feel when you are close, lightning that crackles,
-- beams, breath, rune circles, and monsters that flash and jolt when they are hit, with the
-- damage popping out of them. Each school has its own look: fire embers, frost shards, storm
-- sparks, falling leaves, poison bubbles, earth grit, wind wisps, arcane stars, shadow smoke,
-- motes of light. The server decides what happens; this only shows it.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SpellFX = {}
local camera = workspace.CurrentCamera
local C = Color3.fromRGB
local M = Enum.Material

local TEX = {
	fire = "rbxasset://textures/particles/fire_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	core = "rbxasset://textures/particles/explosion01_core_main.dds",
	shock = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
}
-- each school: its trail particles, how they move, and whether impacts throw grit or shards
local STYLE = {
	fire = { tex = TEX.fire, rise = 8, size = 1.6, debris = C(60, 40, 30), extra = C(255, 210, 120) },
	frost = { tex = TEX.spark, rise = -4, size = 0.8, debris = C(200, 230, 255), shards = true, extra = C(230, 248, 255) },
	storm = { tex = TEX.spark, rise = 0, size = 0.9, debris = C(255, 240, 160), extra = C(255, 255, 220) },
	nature = { tex = TEX.spark, rise = -3, size = 0.9, debris = C(90, 150, 60), extra = C(180, 240, 120) },
	poison = { tex = TEX.smoke, rise = 3, size = 1.4, debris = C(90, 160, 60), extra = C(170, 255, 110) },
	earth = { tex = TEX.smoke, rise = -6, size = 1.2, debris = C(120, 96, 70), shards = true, extra = C(200, 170, 120) },
	wind = { tex = TEX.smoke, rise = 2, size = 1.5, debris = C(220, 230, 220), extra = C(255, 255, 255) },
	arcane = { tex = TEX.spark, rise = 0, size = 1, debris = C(200, 140, 255), extra = C(255, 210, 255) },
	shadow = { tex = TEX.smoke, rise = 2, size = 1.6, debris = C(40, 30, 50), extra = C(150, 90, 220) },
	light = { tex = TEX.spark, rise = 4, size = 1, debris = C(255, 240, 200), extra = C(255, 255, 230) },
}
local function style(school)
	return STYLE[school] or STYLE.arcane
end

local folder = Instance.new("Folder")
folder.Name = "SpellFX"
folder.Parent = workspace

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = props.Parent or folder
	return p
end

local Bank=require(script.Parent:WaitForChild("OriginalAudio"))
local function sound(id, pos, volume, speed)
	local holder = pos and part({ Transparency = 1, Size = Vector3.one, Position = pos }) or nil
	local s = Instance.new("Sound")
	
	s.Volume = volume or 0.5
	s.PlaybackSpeed = (speed or 1) * (0.92 + math.random() * 0.16)
	s.RollOffMaxDistance = 400
	s.RollOffMinDistance = 12
	s.Parent = holder or SoundService
	Bank.play(id,s)
	Debris:AddItem(holder or s, 4)
end
local SFX={cast=34,boom=32,zap=33,hit=29}
local function emitter(parent, color, st, props)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = st.tex
	pe.Color = ColorSequence.new(color:Lerp(st.extra, 0.5), color)
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, st.size), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Speed = NumberRange.new(1, 3)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, st.rise, 0)
	pe.Rate = 60
	pe.RotSpeed = NumberRange.new(-180, 180)
	pe.Rotation = NumberRange.new(0, 360)
	for k, v in pairs(props or {}) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end

-- a shake you feel when something goes off near you
local function shake(pos, power)
	local Movement = require(script.Parent:WaitForChild("Movement"))
	local d = (camera.CFrame.Position - pos).Magnitude
	local amount = power * math.clamp(1 - d / 140, 0, 1)
	if amount > 0.01 and Movement.shake then
		Movement.shake(amount)
	end
end

-- ── the pieces of a spell ──
local function flash(pos, radius, color, st)
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * radius * 0.6, Position = pos, Material = M.Neon, Color = color:Lerp(C(255, 255, 255), 0.45), Transparency = 0 })
	local glow = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * radius * 0.9, Position = pos, Material = M.Neon, Color = color, Transparency = 0.45 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(60, radius * 4 + 8)
	light.Brightness = 6
	light.Parent = core
	TweenService:Create(core, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * radius * 1.4, Transparency = 1 }):Play()
	TweenService:Create(glow, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * radius * 2.4, Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	Debris:AddItem(core, 0.6)
	Debris:AddItem(glow, 0.6)
end

local function shockwave(pos, radius, color, t)
	local r = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2, 2), CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = M.Neon, Color = color, Transparency = 0.15 })
	TweenService:Create(r, TweenInfo.new(t or 0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, radius * 2.2, radius * 2.2), Transparency = 1 }):Play()
	Debris:AddItem(r, (t or 0.45) + 0.1)
end

local Perf = require(script.Parent:WaitForChild("Perf"))
local function particles(pos, color, st, n, speed)
	if Perf.low then
		n = math.ceil(n * 0.35)
	end
	local holder = part({ Transparency = 1, Size = Vector3.one, Position = pos })
	local pe = emitter(holder, color, st, { Rate = 0, Speed = NumberRange.new(speed * 0.4, speed), Lifetime = NumberRange.new(0.4, 0.9), Drag = 3,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, st.size * 1.5), NumberSequenceKeypoint.new(1, 0) }) })
	pe:Emit(n)
	-- a puff of smoke that hangs for a moment
	local smoke = emitter(holder, color:Lerp(C(40, 40, 40), 0.6), { tex = TEX.smoke, size = 3, rise = 3, extra = C(80, 80, 80) },
		{ Rate = 0, Speed = NumberRange.new(2, 6), Lifetime = NumberRange.new(0.8, 1.4), LightEmission = 0, Transparency = NumberSequence.new(0.55, 1) })
	smoke:Emit(math.floor(n / 4))
	Debris:AddItem(holder, 2)
end

local function debris(pos, color, st, n, power)
	if Perf.low then
		n = math.floor(n / 3)
	end
	for _ = 1, n do
		local s = math.random() * 0.6 + 0.3
		local p = Instance.new("Part")
		p.Size = st.shards and Vector3.new(s * 0.5, s * 1.6, s * 0.5) or Vector3.one * s
		p.CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Color = (math.random() < 0.5) and st.debris or color
		p.Material = st.shards and M.Glass or M.Slate
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Anchored = false
		p.AssemblyLinearVelocity = Vector3.new(math.random() - 0.5, 0.6 + math.random(), math.random() - 0.5) * power
		p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		p.Parent = folder
		TweenService:Create(p, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.zero }):Play()
		Debris:AddItem(p, 1.3)
	end
end

-- a scorch on the ground that fades
local function scorch(pos, radius, color)
	local s = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, radius * 1.4, radius * 1.4), CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = M.SmoothPlastic, Color = color:Lerp(C(20, 16, 14), 0.75), Transparency = 0.35 })
	TweenService:Create(s, TweenInfo.new(4, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	Debris:AddItem(s, 4.1)
end

local function explode(pos, radius, color, school, big)
	local st = style(school)
	flash(pos, radius, color, st)
	shockwave(pos, radius, color)
	particles(pos, color, st, big and 60 or 30, big and 40 or 26)
	debris(pos, color, st, big and 12 or 6, big and 55 or 35)
	if big then
		scorch(pos, radius, color)
	end
	sound(SFX.boom, pos, big and 0.32 or 0.16, big and 0.7 or 1.1)
	shake(pos, big and 1 or 0.45)
end

-- ── shots in flight ──
local shots = {}
local function startShot(id, from, vel, size, color, school, target)
	local st = style(school)
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 1.1, Position = from, Material = M.Neon, Color = color:Lerp(C(255, 255, 255), 0.35) })
	local halo = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 2.4, Position = from, Material = M.Neon, Color = color, Transparency = 0.6, Parent = core })
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, size * 0.5, 0)
	a0.Parent = core
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -size * 0.5, 0)
	a1.Parent = core
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color:Lerp(C(255, 255, 255), 0.4), color)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.FaceCamera = true
	trail.Parent = core
	emitter(core, color, st, { Rate = Perf.low and 25 or 90 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 3
	light.Parent = core
	shots[id] = { core = core, halo = halo, pos = from, vel = vel, target = target, t = 0, color = color, school = school, size = size }
	-- the sound of it leaving your staff, if it is yours
	if (camera.CFrame.Position - from).Magnitude < 12 then
		sound(SFX.cast, nil, 0.07, 1.4)
	end
end

local function endShot(id, pos)
	local s = shots[id]
	if not s then
		return
	end
	shots[id] = nil
	s.core:Destroy()
	explode(pos or s.pos, math.max(3, s.size * 4), s.color, s.school, s.size >= 1)
end

RunService.RenderStepped:Connect(function(dt)
	for id, s in pairs(shots) do
		s.t = s.t + dt
		if s.target and s.target.Parent and s.target.PrimaryPart then
			local want = (s.target.PrimaryPart.Position - s.pos).Unit * s.vel.Magnitude
			s.vel = s.vel:Lerp(want, math.min(1, dt * 5))
		end
		s.pos = s.pos + s.vel * dt
		s.core.CFrame = CFrame.lookAt(s.pos, s.pos + s.vel)
		s.halo.CFrame = s.core.CFrame
		if s.t > 3 then
			-- the server never said where it ended: let it fizzle
			shots[id] = nil
			s.core:Destroy()
		end
	end
end)

-- ── the server's word on what happened ──
local Arts=require(script.Parent:WaitForChild("SpellArts"))
local Audio=require(script.Parent:WaitForChild("CombatAudio"))
local HANDLERS = {}
function HANDLERS.cue(pos,kind,id,elite)
	Audio.play(kind,id,pos,elite)
end
function HANDLERS.inscription(pos,index)
	Audio.play("impact",index,pos)
	Arts.impact(pos,index,Perf.low,part)
end
function HANDLERS.proj(id, from, vel, size, color, school, target)
	startShot(id, from, vel, size, color, school, target)
end
function HANDLERS.projEnd(id, pos)
	endShot(id, pos)
end
function HANDLERS.burst(pos, radius, color, school)
	explode(pos, radius, color, school, radius >= 6)
end
function HANDLERS.ring(pos, radius, color, school)
	shockwave(pos, radius, color, 0.6)
	particles(pos, color, style(school), 20, radius)
	shake(pos, 0.35)
end
function HANDLERS.sparks(pos, color, n, school)
	particles(pos, color, style(school), math.min(n or 20, 60), 22)
end
function HANDLERS.rune(pos, radius, color, t, school)
	local disc = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, radius * 2, radius * 2), CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = M.Neon, Color = color, Transparency = 0.55 })
	local inner = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, radius * 1.5, radius * 1.5), CFrame = disc.CFrame, Material = M.SmoothPlastic, Color = C(18, 12, 28), Transparency = 0.4 })
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		part({ Size = Vector3.new(0.25, radius * 0.18, radius * 0.5), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * radius * 0.86, 0.2, math.sin(a) * radius * 0.86)) * CFrame.Angles(0, -a, 0),
			Material = M.Neon, Color = color, Transparency = 0.2, Parent = disc })
	end
	local spin = RunService.RenderStepped:Connect(function(dt)
		disc.CFrame = disc.CFrame * CFrame.Angles(dt * 1.2, 0, 0)
	end)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 2
	light.Brightness = 2
	light.Parent = disc
	t = t or 2
	TweenService:Create(disc, TweenInfo.new(t, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	TweenService:Create(inner, TweenInfo.new(t, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
	task.delay(t, function()
		spin:Disconnect()
		disc:Destroy()
		inner:Destroy()
	end)
end
function HANDLERS.zap(a, b, color, school)
	for pass = 1, 2 do
		local prev = a
		for k = 1, 9 do
			local p = a:Lerp(b, k / 9)
			if k < 9 then
				p = p + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6
			end
			local seg = part({ Size = Vector3.new(pass == 1 and 0.5 or 1.4, pass == 1 and 0.5 or 1.4, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p),
				Material = M.Neon, Color = pass == 1 and C(255, 255, 255) or color, Transparency = pass == 1 and 0 or 0.6 })
			TweenService:Create(seg, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			Debris:AddItem(seg, 0.3)
			prev = p
		end
	end
	flash(b, 4, color, style(school))
	particles(b, color, style(school), 18, 24)
	sound(SFX.zap, b, 0.2, 0.6)
	shake(b, 0.3)
end
function HANDLERS.beam(a, b, color, school)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	local core = part({ Size = Vector3.new(0.9, 0.9, len), CFrame = cf, Material = M.Neon, Color = color:Lerp(C(255, 255, 255), 0.5) })
	local glow = part({ Size = Vector3.new(3, 3, len), CFrame = cf, Material = M.Neon, Color = color, Transparency = 0.55 })
	TweenService:Create(core, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.new(0.05, 0.05, len) }):Play()
	TweenService:Create(glow, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.new(0.2, 0.2, len), Transparency = 1 }):Play()
	Debris:AddItem(core, 0.5)
	Debris:AddItem(glow, 0.5)
	explode(b, 5, color, school, false)
end
function HANDLERS.cone(origin, dir, color, school)
	local st = style(school)
	local holder = part({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.lookAt(origin, origin + dir) })
	local pe = emitter(holder, color, st, { Rate = 0, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(22, 22), Speed = NumberRange.new(45, 70),
		Lifetime = NumberRange.new(0.4, 0.6), Drag = 2, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 6) }) })
	pe:Emit(90)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 30
	light.Brightness = 4
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	Debris:AddItem(holder, 1.2)
	shake(origin, 0.25)
end
-- a great foe's marked ground bursting
function HANDLERS.boom(pos, radius)
	shake(pos, 0.35)
	local holder = part({ Transparency = 1, Size = Vector3.one, Position = pos + Vector3.new(0, 1, 0) })
	local light = Instance.new("PointLight")
	light.Range = radius * 2.5
	light.Brightness = 3
	light.Color = C(255, 210, 160)
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(0.45), { Brightness = 0 }):Play()
	Debris:AddItem(holder, 0.5)
end
-- someone drinks from a flask: a warm glow round them
function HANDLERS.flask(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local glow = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3, CFrame = root.CFrame, Material = M.Neon, Color = C(255, 170, 90), Transparency = 0.5 })
	TweenService:Create(glow, TweenInfo.new(0.7), { Size = Vector3.one * 9, Transparency = 1 }):Play()
	Debris:AddItem(glow, 0.75)
end
-- a monster has noticed you
function HANDLERS.alert(model, pos)
	local holder = part({ Transparency = 1, Size = Vector3.one * 0.2, Position = pos })
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(40, 60)
	g.AlwaysOnTop = true
	g.MaxDistance = 160
	g.Parent = holder
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "!"
	t.TextColor3 = C(255, 70, 50)
	t.TextStrokeTransparency = 0
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Parent = g
	local sc = Instance.new("UIScale")
	sc.Scale = 0.2
	sc.Parent = t
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(t, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	-- it follows the monster for the moment it shows
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local root = model and model.Parent and model.PrimaryPart
		if root then
			holder.Position = root.Position + Vector3.new(0, (pos - root.Position).Y, 0)
		end
	end)
	task.delay(1.4, function()
		conn:Disconnect()
		holder:Destroy()
	end)
	sound(SFX.zap, pos, 0.12, 1.6)
end

-- a monster takes a hit: it flashes, the number pops out of it
function HANDLERS.hit(model, pos, amount, color, killed)
	require(script.Parent:WaitForChild("MonsterRig")).hit(model)
	if model and model.Parent then
		local h = Instance.new("Highlight")
		h.FillColor = C(255, 255, 255)
		h.FillTransparency = 0.25
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee = model
		h.Parent = folder
		TweenService:Create(h, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
		Debris:AddItem(h, 0.2)
	end
	local holder = part({ Transparency = 1, Size = Vector3.one * 0.2, Position = pos + Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2) })
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(90, 40)
	g.AlwaysOnTop = true
	g.Parent = holder
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = tostring(math.floor(amount + 0.5))
	t.TextColor3 = (color or C(255, 230, 160)):Lerp(C(255, 255, 255), 0.3)
	t.TextStrokeTransparency = 0
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Parent = g
	local sc = Instance.new("UIScale")
	sc.Scale = 1.6
	sc.Parent = t
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = amount >= 40 and 1.2 or 0.9 }):Play()
	TweenService:Create(holder, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = holder.Position + Vector3.new(0, 6, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.45), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(holder, 1)
	if killed then
		particles(pos, color or C(255, 255, 255), style("light"), 40, 30)
		elseif model and model.Parent then
		Audio.play("hurt",model:GetAttribute("Signature"),pos,model:GetAttribute("Elite"))
	end
end

-- your own cast: a flash at the staff the moment you click, before the server answers
function SpellFX.muzzle(pos, color)
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Position = pos, Material = M.Neon, Color = color:Lerp(C(255, 255, 255), 0.5) })
	TweenService:Create(core, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 2.6, Transparency = 1 }):Play()
	Debris:AddItem(core, 0.2)
end

function SpellFX.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FX")
	remote.OnClientEvent:Connect(function(kind, ...)
		local h = HANDLERS[kind]
		if h then
			-- The server can have several distant realms active at once.
			local a, b = ...
			local pos = typeof(a) == "Vector3" and a or b
			if kind ~= "projEnd" and typeof(pos) == "Vector3" and (workspace.CurrentCamera.CFrame.Position - pos).Magnitude > 600 then
				return
			end
			local ok, err = pcall(h, ...)
			if not ok then
				warn("[Wizard Meadow] effect " .. tostring(kind) .. ": " .. tostring(err))
			end
		end
	end)
end

return SpellFX
