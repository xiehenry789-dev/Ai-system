-- Monsters (and the people of the villages) that move like living things. Each is built from the
-- browser game's own parts (body, head, legs, arms, wings, tail, jaws, rings...) hung on joints
-- (Models.Rigs), and every frame those joints are posed and eased smoothly towards the pose:
--   walking and running: a stride that grows with speed, four-legged beasts in a trot, many-legged
--     ones in a scuttle, people swinging their arms; the body bobs, leans into the run, sways
--   standing about: breathing, a look round, a tail or ear twitch, wings folded and stirring
--   the wind-up before an attack: rearing back, arms raised, crouched to pounce, jaws wide
--   the attack itself: a fast strike, an overhead slam, a leap, a spit
--   a hit: a hard flinch away from it
--   flying: hovering, banking into turns, wings beating faster when moving
--   dying: legs buckle, it keels over, sinks and fades
--   appearing: it fades in and rises up
--   people: shifting their weight while they stand, talking with their hands when spoken to,
--     and a wave when you walk up to them
-- Every part of every rig is moved in one batch each frame (BulkMoveTo).
local RunService = game:GetService("RunService")
local Perf = require(script.Parent:WaitForChild("Perf"))

local Bestiary=require(script.Parent:WaitForChild("Bestiary"))
local Audio=require(script.Parent:WaitForChild("CombatAudio"))
local MonsterRig = {}
local rigs = {}
local byModel = {}
local camera = workspace.CurrentCamera

local function category(name)
	local word = string.match(name, "^(%a+)") or name
	return word, tonumber(string.match(name, "(%d+)$")) or 0
end
local SPIN = { ring = true, rings = true, rot = true, halo = true, orbs = true, cr = true, core = true, hub = true, pr = true, roll = true }

local function easeOut(x)
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end

-- ── a designed monster's finishing touches ──
-- Its own colours, nudged a little per individual so a pack aren't clones; the glow it strikes
-- with; and for bosses and guardians a slowly turning circle of runes at their feet, a light, and
-- motes rising round them.
local function glowOf(built, fallback)
	local best, bv = nil, 0
	for _, list in pairs(built) do
		for _, m in ipairs(list) do
			local p = m.part
			if p.Material == Enum.Material.Neon then
				local _, sat, v = p.Color:ToHSV()
				if v + sat > bv then
					best, bv = p.Color, v + sat
				end
			end
		end
	end
	return best or fallback
end

local function auraParts(r, color, size)
	local f = Instance.new("Folder")
	f.Name = "BossAura"
	f.Parent = workspace
	local function piece(props)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = color
		for k, v in pairs(props) do
			p[k] = v
		end
		p.Parent = f
		return p
	end
	local radius = math.clamp(math.max(size.X, size.Z) * 0.75, 3.5, 16)
	local list = {}
	-- the circle: a faint disc, a ring of runes and an inner ring turning the other way
	local disc = piece({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, radius * 2, radius * 2), Transparency = 0.82 })
	table.insert(list, { part = disc, off = CFrame.Angles(0, 0, math.pi / 2), spin = 0, alpha = 0.82 })
	local n = 12
	for i = 1, n do
		local a = i * math.pi * 2 / n
		local rune = piece({ Size = Vector3.new(radius * 0.22, 0.08, radius * (i % 3 == 0 and 0.12 or 0.06)), Transparency = 0.25 })
		table.insert(list, { part = rune, off = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius * 0.9) * CFrame.Angles(0, i % 2 * 0.6, 0), spin = 0.5, alpha = 0.25 })
	end
	for i = 1, 6 do
		local a = i * math.pi / 3
		local tick = piece({ Size = Vector3.new(0.12, 0.08, radius * 0.4), Transparency = 0.4 })
		table.insert(list, { part = tick, off = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius * 0.5), spin = -0.8, alpha = 0.4 })
	end
	-- light and rising motes, from the middle of the circle
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 3
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = disc
	if not Perf.low then
		local motes = Instance.new("ParticleEmitter")
		motes.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		motes.LightEmission = 1
		motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		motes.Lifetime = NumberRange.new(1.6, 2.6)
		motes.Speed = NumberRange.new(2, 4)
		motes.SpreadAngle = Vector2.new(12, 12)
		motes.Rate = 10 + radius
		motes.Shape = Enum.ParticleEmitterShape.Cylinder
		motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		motes.EmissionDirection = Enum.NormalId.Right -- the disc's X axis points up
		motes.Parent = disc
	end
	return { folder = f, list = list, light = light }
end

local function dress(r, model, sig)
	local elite = model:GetAttribute("Elite")
	local size = model:GetAttribute("BodySize") or Vector3.new(4, 4, 4)
	-- a pack member's own shade: the hue a touch warmer or cooler, a touch lighter or darker
	local dh = ((sig * 37) % 101 / 100 - 0.5) * 0.04
	local dv = ((sig * 53) % 97 / 96 - 0.5) * 0.16
	r.colors = {}
	for _, list in pairs(r.built) do
		for _, m in ipairs(list) do
			local p = m.part
			if p:IsA("Part") or p:IsA("WedgePart") or p:IsA("CornerWedgePart") then
				if p.Material ~= Enum.Material.Neon and not elite then
					local h, sat, v = p.Color:ToHSV()
					p.Color = Color3.fromHSV((h + dh) % 1, sat, math.clamp(v * (1 + dv), 0, 1))
				end
				r.colors[p] = p.Color
			end
		end
	end
	local glow = glowOf(r.built, model:GetAttribute("HideColor") or Color3.fromRGB(255, 200, 120))
	r.fx = { signature = sig, glow = glow, h = size.Y }
	if elite then
		r.aura = auraParts(r, glow, size)
	end
end

function MonsterRig.add(marker, def, built, scale)
	local model = marker.Parent
	local r = { marker = marker, def = def, built = built, scale = scale, phase = math.random() * 6, hitT = -10, actT = -10, act = nil, windT = 0.5, model = model,
		seed = math.random() * 10, joints = {}, counts = {}, cur = {}, born = os.clock(), lookT = 0, look = 0, lastYaw = nil, bank = 0, person = def.base == "person" }
	local legY, armY
	for _, p in ipairs(def.parts) do
		r.joints[p.name] = CFrame.new(p.joint.Position * scale) * p.joint.Rotation
		r.cur[p.name] = Vector3.zero
		local word = category(p.name)
		r.counts[word] = (r.counts[word] or 0) + 1
		if p.name == "legL" then
			legY = p.joint.Position.Y
		elseif p.name == "armL" then
			armY = p.joint.Position.Y
		end
	end
	r.quad = not r.person and legY and armY and math.abs(legY - armY) < 0.6
	r.heavy = def.base == "golem" or def.base == "treant" or def.base == "yeti" or def.base == "mycogiant" or def.base == "obknight"
	r.flyer = (r.counts.W or 0) > 0 or (r.counts.batw or 0) > 0
	if model and model:IsA("Model") then
		r.root = model:FindFirstChild("HumanoidRootPart")
		r.hum = model:FindFirstChildOfClass("Humanoid")
		byModel[model] = r
		model:GetAttributeChangedSignal("TalkN"):Connect(function()
			r.talkT = os.clock()
		end)
		local sig = model:GetAttribute("Signature")
		if sig and not def.signature and not r.person then
			dress(r, model, sig)
		end
		model:GetAttributeChangedSignal("ActN"):Connect(function()
			r.act = model:GetAttribute("Act")
			r.actT = os.clock()
			local n = def.signature or sig
			if n and r.act~="wind" and r.root and (camera.CFrame.Position-r.root.Position).Magnitude<175 then
				Audio.play(r.act=="special" and "special" or "attack",n,r.root.Position,model:GetAttribute("Elite"))
				Bestiary.flash(r,Perf.low)
			end
			r.windT = model:GetAttribute("WindT") or 0.5
		end)
	end
	-- fade in
	for _, list in pairs(built) do
		for _, m in ipairs(list) do
			m.part.Transparency = 1
		end
	end
	rigs[marker] = r
	return r
end

function MonsterRig.remove(marker)
	local r = rigs[marker]
	if not r then
		return
	end
	rigs[marker] = nil
	if r.aura then
		r.aura.folder:Destroy()
		r.aura = nil
	end
	if r.model then
		byModel[r.model] = nil
	end
	for _, list in pairs(r.built) do
		for _, m in ipairs(list) do
			m.part:Destroy()
		end
	end
end

-- a spell landed on this monster (from where, if known)
function MonsterRig.hit(model, from)
	local r = model and byModel[model]
	if r then
		r.hitT = os.clock()
		r.hitFrom = from
		-- a white flash where it was struck
		if r.colors and not r.flashing then
			r.flashing = true
			for p, c in pairs(r.colors) do
				p.Color = c:Lerp(Color3.new(1, 1, 1), 0.6)
			end
			task.delay(0.09, function()
				for p, c in pairs(r.colors) do
					if p.Parent then
						p.Color = c
					end
				end
				r.flashing = false
			end)
		end
	end
end

-- the pose of one part: angles (x, y, z) it should be turned to, on top of its joint
local function pose(r, word, i, side, mv, t, ph, st)
	local act, k, wind, dying = st.act, st.k, st.wind, st.dying
	if dying > 0 then
		-- legs buckle, arms go limp, wings fold, everything droops
		if word == "legL" or word == "legR" or word == "legs" then
			return Vector3.new(r.quad and 0.9 or -0.9 * dying, 0, (side ~= 0 and side or 1) * 0.4 * dying) * dying
		elseif word == "armL" or word == "armR" or word == "arms" or word == "arm" then
			return Vector3.new(0.3, 0, (word == "armL" and -0.6 or 0.6)) * dying
		elseif word == "W" or word == "batw" then
			return Vector3.new(0, 0, (side ~= 0 and side or 1) * -0.8 * dying)
		elseif word == "head" then
			return Vector3.new(0.6 * dying, 0, 0.3 * dying)
		end
		return Vector3.zero
	end
	if word == "legL" or word == "legR" or word == "armL" or word == "armR" then
		local sw = math.sin(ph)
		if r.quad then
			local s = (word == "legL" or word == "armR") and 1 or -1
			local x = sw * (0.55 + 0.35 * mv) * mv * s
			if wind > 0 then
				-- crouched, ready to spring
				x = (word == "legL" or word == "legR") and 0.55 * wind or -0.65 * wind
			elseif act == "lunge" then
				x = (word == "legL" or word == "legR") and -1.2 * k or 1.0 * k
			end
			return Vector3.new(x, 0, 0)
		end
		if word == "legL" or word == "legR" then
			local s = word == "legL" and 1 or -1
			local x = sw * (0.45 + 0.35 * mv) * mv * s
			if wind > 0 and (st.windKind == "slam") then
				x = 0.25 * wind * s
			end
			return Vector3.new(x, 0, 0)
		end
		-- arms: swing opposite the legs, and do the fighting
		local s = word == "armL" and -1 or 1
		local a = s * math.sin(ph) * (0.35 + 0.3 * mv) * mv + math.sin(t * 1.7 + (word == "armL" and 0 or 1)) * 0.04
		local z = s * (0.08 + (r.person and 0.04 or 0))
		if r.person and st.wave > 0 and word == "armR" then
			-- the right hand up, waving side to side
			return Vector3.new(-2.7 * st.wave, 0, (0.25 + math.sin(t * 10) * 0.4) * st.wave)
		elseif r.person and st.talk > 0 then
			-- talking with their hands: forearms out, beating time with what they say
			local g = st.talk * (1 - mv)
			if word == "armR" then
				a = a + (-0.75 + math.sin(t * 3.4) * 0.35 + math.sin(t * 7.1) * 0.08) * g
				z = z + 0.18 * g
			else
				a = a + (-0.35 + math.sin(t * 2.5 + 1.3) * 0.22) * g
				z = z - 0.12 * g
			end
		end
		if wind > 0 then
			-- raised high (both for a slam, the right one for a strike, drawn back for a shot)
			if st.windKind == "slam" or st.windKind == "special" then
				a = -2.9 * wind
				z = s * 0.25 * wind
			elseif st.windKind == "shoot" then
				a = (word == "armR" and -1.6 or -0.9) * wind
			else
				a = word == "armR" and -2.5 * wind or -0.5 * wind
			end
		elseif act == "slam" or act == "special" then
			a = -2.9 + 3.6 * k
		elseif act == "strike" then
			a = word == "armR" and (-2.5 + 3.3 * k) or -0.5 + 0.6 * k
		elseif act == "shoot" then
			a = (word == "armR" and -1.6 or -0.9) * (1 - k)
		end
		return Vector3.new(a, 0, z)
	elseif word == "legs" then
		local n = r.counts.legs or 4
		if n >= 6 then
			local p = ph * 1.6 + (i % 2) * math.pi + (i < n / 2 and 0 or math.pi * 0.5)
			local lift = wind > 0 and 0.4 * wind or 0
			return Vector3.new(math.cos(p) * 0.22 * mv, 0, (math.sin(p) * 0.45 * mv + lift) * (side ~= 0 and side or 1))
		end
		local x = math.sin(ph + (i % 2) * math.pi + (i >= 2 and math.pi * 0.5 or 0)) * (0.5 + 0.3 * mv) * mv
		if wind > 0 then
			x = (i < 2 and -0.5 or 0.5) * wind
		end
		return Vector3.new(x, 0, 0)
	elseif word == "arms" or word == "arm" then
		local a = math.sin(ph + i * math.pi) * 0.4 * mv + math.sin(t * 2 + i) * 0.08
		if wind > 0 then
			a = -2.4 * wind
		elseif act then
			a = -2.4 + 3 * k
		end
		return Vector3.new(a, 0, 0)
	elseif word == "W" or word == "batw" or word == "wings" then
		local s = side ~= 0 and side or ((i % 2 == 0) and -1 or 1)
		local rate = (r.flyer and 9 or 6) + mv * 5 + (wind > 0 and 6 or 0)
		local beat = math.sin(t * rate + r.seed + i)
		local spread = r.flyer and 0.25 or -0.35
		return Vector3.new(0, 0, s * (spread + beat * (r.flyer and 0.75 or 0.15) + (wind > 0 and 0.4 * wind or 0)))
	elseif word == "tail" or word == "segs" or word == "coil" or word == "strands" or word == "sp" or word == "strips" or word == "F" or word == "spikes" then
		local amp = 0.16 + 0.22 * mv + (wind > 0 and 0.2 * wind or 0)
		local w = math.sin(t * (2.6 + 2 * mv) - i * 0.75 + r.seed) * amp
		if word == "segs" then
			return Vector3.new(math.sin(t * 2.4 - i * 0.8) * 0.12 - (wind > 0 and 0.25 * wind or 0), w, 0)
		end
		if word == "strands" then
			return Vector3.new(w * 0.6, w * 0.3, 0)
		end
		return Vector3.new(word == "tail" and (wind > 0 and -0.4 * wind or 0) or 0, w, 0)
	elseif word == "head" then
		-- looks round now and then when idle; snaps to you when it attacks
		local x = math.sin(ph * 2) * 0.06 * mv + math.sin(t * 1.1 + r.seed) * 0.05
		local y = r.look * (1 - mv)
		if wind > 0 then
			x = x - 0.3 * wind
			y = 0
		elseif act then
			x = x + (act == "lunge" and -0.3 or 0.35) * k
		end
		return Vector3.new(x, y, math.sin(ph * 0.5) * 0.08 * mv)
	elseif word == "up" or word == "mouth" or word == "tongue" or word == "jaw" then
		local open = 0.05 + math.sin(t * 2 + r.seed) * 0.04
		if wind > 0 then
			open = 0.75 * wind
		elseif act then
			open = 0.75 * (1 - k)
		end
		return Vector3.new(-open, 0, 0)
	elseif word == "lo" then
		return Vector3.new(wind > 0 and 0.5 * wind or (act and 0.5 * (1 - k) or 0.04), 0, 0)
	end
	return Vector3.zero
end

local batchParts, batchCFs, batchN = {}, {}, 0
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	batchN = 0
	local camPos = camera.CFrame.Position
	local ease = 1 - math.exp(-dt * 16)
	for marker, r in pairs(rigs) do
		if not marker.Parent then
			MonsterRig.remove(marker)
		else
			MonsterRig.step(r, marker, now, dt, camPos, ease)
		end
	end
	for i = batchN + 1, #batchParts do
		batchParts[i], batchCFs[i] = nil, nil
	end
	if batchN > 0 then
		workspace:BulkMoveTo(batchParts, batchCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

function MonsterRig.step(r, marker, now, dt, camPos, ease)
	do
		local base = marker.CFrame
		local near = (base.Position - camPos).Magnitude < (Perf.low and 140 or 340)
		-- speed, and how fast it is turning (for banking)
		local speed = 0
		if r.root and r.root.Parent then
			local v = r.root.AssemblyLinearVelocity
			speed = Vector3.new(v.X, 0, v.Z).Magnitude
		end
		local maxSpeed = (r.hum and r.hum.WalkSpeed > 1) and r.hum.WalkSpeed or 12
		local mv = math.clamp(speed / math.max(maxSpeed, 6), 0, 1)
		local yaw = math.atan2(base.LookVector.X, base.LookVector.Z)
		local turn = 0
		if r.lastYaw and dt > 0 then
			turn = math.atan2(math.sin(yaw - r.lastYaw), math.cos(yaw - r.lastYaw)) / dt
		end
		r.lastYaw = yaw
		r.bank = r.bank + (math.clamp(-turn * 0.12, -0.5, 0.5) - r.bank) * math.min(1, dt * 5)
		r.phase = r.phase + dt * ((speed / 3) * (r.heavy and 2.2 or (r.person and 2.8 or 3.4)) + 0.4)
		local ph, t = r.phase, now + r.seed
		if r.def.signature then ph=ph*r.def.stride end
		-- the state: winding up, attacking, hit, dying
		local at = now - r.actT
		local st = { act = nil, k = 0, wind = 0, windKind = nil, dying = 0, talk = 0, wave = 0 }
		if r.person then
			-- talking for a few seconds after each line, easing in and out
			local since = now - (r.talkT or -100)
			if since < 4.5 then
				st.talk = math.clamp(since / 0.3, 0, 1) * math.clamp((4.5 - since) / 0.6, 0, 1)
			end
			-- a wave when you come up to them, now and then
			local mine = game:GetService("Players").LocalPlayer.Character
			local myRoot = mine and mine:FindFirstChild("HumanoidRootPart")
			local me = myRoot and myRoot.Position or camPos
			if r.root and mv < 0.1 and st.talk == 0 and now > (r.waveNext or 0) and (r.root.Position - me).Magnitude < 22 then
				r.waveNext = now + 30 + math.random() * 30
				r.waveT = now
			end
			local w = now - (r.waveT or -100)
			if w < 1.8 then
				st.wave = math.clamp(w / 0.3, 0, 1) * math.clamp((1.8 - w) / 0.4, 0, 1)
			end
		end
		if r.act == "wind" and at < r.windT + 0.05 then
			st.wind = easeOut(at / math.max(0.15, r.windT * 0.8))
			st.windKind = r.model and r.model:GetAttribute("WindKind") or "strike"
		elseif r.act and r.act ~= "wind" and at < 0.45 then
			st.act = r.act
			st.k = easeOut(at / 0.22)
		end
		local dead = r.hum and r.hum.Health <= 0
		if dead and not r.diedAt then
			r.diedAt = now
		end
		if r.diedAt then
			st.dying = easeOut((now - r.diedAt) / 0.6)
		end
		-- the occasional look round
		if now > r.lookT then
			r.lookT = now + 2 + math.random() * 4
			r.lookTo = (math.random() - 0.5) * 1.2
		end
		r.look = r.look + ((r.lookTo or 0) - r.look) * math.min(1, dt * 3)
		local hk = math.max(0, 1 - (now - r.hitT) / 0.3)
		hk = hk * hk
		-- the whole body
		local rootCF = base
		if near then
			local bob = math.abs(math.cos(ph)) * 0.18 * mv * r.scale * (r.heavy and 0.6 or 1)
			local breathe = math.sin(t * 2.2) * 0.06 * r.scale * (1 - mv)
			local hover = r.flyer and math.sin(t * 2.6) * 0.5 * r.scale or 0
			local lean = 0.12 * mv
			local roll = math.sin(ph) * 0.045 * mv + (r.flyer and r.bank or 0)
			if r.person then
				-- standing about: weight from one foot to the other; a nod while talking
				roll = roll + math.sin(t * 0.55) * 0.03 * (1 - mv)
				lean = lean + math.sin(t * 4.2) * 0.035 * st.talk + 0.05 * st.wave
			end
			if st.wind > 0 then
				lean = lean - 0.22 * st.wind
			elseif st.act == "lunge" then
				lean = lean + 0.3 * (1 - st.k)
			elseif st.act == "slam" or st.act == "strike" then
				lean = lean + 0.28 * math.sin(st.k * math.pi)
			end
			local sink = 0
			if st.dying > 0 then
				roll = roll + 1.35 * st.dying
				sink = -0.35 * st.dying * r.scale
			end
			rootCF = base * CFrame.new(0, bob + breathe + hover + sink + (st.wind > 0 and r.quad and -0.25 * st.wind * r.scale or 0), 0)
				* CFrame.Angles(lean - hk * 0.4, 0, roll + hk * 0.12 * ((r.seed % 2 > 1) and 1 or -1))
		end
		-- fading in when it appears, out when it is dead
		local fade = 0
		local born = now - r.born
		if born < 0.5 then
			fade = 1 - born / 0.5
			rootCF = rootCF * CFrame.new(0, -(1 - easeOut(born / 0.5)) * 1.2 * r.scale, 0)
		end
		if r.diedAt and now - r.diedAt > 1.1 then
			fade = math.clamp((now - r.diedAt - 1.1) / 0.9, 0, 1)
		end
		if near and r.def.signature then
			rootCF=rootCF*Bestiary.motion(r.def,t,ph,mv,st)
		end
		local cfs = { root = rootCF }
		for _, p in ipairs(r.def.parts) do
			local cf
			if p.name == "root" then
				cf = rootCF
			else
				cf = (cfs[p.parent or "root"] or rootCF) * r.joints[p.name]
				local word, i = category(p.name)
				if SPIN[word] then
					local dir = (i % 2 == 0) and 1 or -1
					cf = cf * CFrame.Angles(word == "roll" and t * 4 * mv or 0, word ~= "roll" and t * 1.8 * dir + i or 0, word == "rings" and math.sin(t + i) * 0.4 or 0)
				elseif near then
					local want = pose(r, word, i, p.side, mv, t, ph, st)
					local c = r.cur[p.name]
					c = c + (want - c) * ease
					r.cur[p.name] = c
					cf = cf * CFrame.Angles(c.X, c.Y, c.Z)
				end
			end
			cfs[p.name] = cf
			local list = r.built[p.name]
			if list then
				for _, m in ipairs(list) do
					batchN = batchN + 1
					batchParts[batchN], batchCFs[batchN] = m.part, cf * m.offset
					if m.part.Transparency ~= fade then
						m.part.Transparency = fade
					end
				end
			end
		end
		-- the boss's circle of runes, flat on the ground under it, turning
		if r.aura then
			local feet = CFrame.new(base.Position + Vector3.new(0, 0.12, 0))
			local pulse = 0.5 + 0.5 * math.sin(now * 2.2 + r.seed)
			for _, a in ipairs(r.aura.list) do
				batchN = batchN + 1
				batchParts[batchN], batchCFs[batchN] = a.part, feet * CFrame.Angles(0, now * a.spin, 0) * a.off
				local tr = a.alpha + (1 - a.alpha) * fade
				if a.spin == 0 then
					tr = tr + (1 - tr) * 0.25 * pulse
				end
				a.part.Transparency = tr
			end
			r.aura.light.Brightness = (1 - fade) * (1.1 + 0.5 * pulse)
		end
	end
end

return MonsterRig
