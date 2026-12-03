-- Monsters that move like they do in the browser game. Each one is built from its own parts
-- (body, head, legs, arms, wings, tail segments, jaws, rings...) hung on joints (Models.Rigs),
-- and every frame those parts are swung: legs stride with the monster's speed (four-legged
-- beasts in a trot, many-legged ones in a scuttle), arms swing and rise to strike or slam,
-- wings beat, tails and worm bodies ripple, jaws open to bite, heads bob, rings and halos turn,
-- the whole body leans into a run, bobs on each step, sways, and flinches when it is hit.
local RunService = game:GetService("RunService")

local MonsterRig = {}
local rigs = {}
local camera = workspace.CurrentCamera
local byModel = {}

local function category(name)
	local word = string.match(name, "^(%a+)") or name
	return word, tonumber(string.match(name, "(%d+)$")) or 0
end

function MonsterRig.add(marker, def, built, scale)
	local model = marker.Parent
	local r = { marker = marker, def = def, built = built, scale = scale, phase = math.random() * 6, hitT = -10, actT = -10, act = nil, model = model,
		seed = math.random() * 10, joints = {}, counts = {} }
	local legY, armY
	for _, p in ipairs(def.parts) do
		r.joints[p.name] = CFrame.new(p.joint.Position * scale) * p.joint.Rotation
		local word = category(p.name)
		r.counts[word] = (r.counts[word] or 0) + 1
		if p.name == "legL" then
			legY = p.joint.Position.Y
		elseif p.name == "armL" then
			armY = p.joint.Position.Y
		end
	end
	-- four-legged when the "arms" are really hind legs at the same height as the front ones
	r.quad = legY and armY and math.abs(legY - armY) < 0.6
	r.heavy = def.base == "golem" or def.base == "treant" or def.base == "yeti" or def.base == "mycogiant"
	if model and model:IsA("Model") then
		r.root = model:FindFirstChild("HumanoidRootPart")
		r.hum = model:FindFirstChildOfClass("Humanoid")
		byModel[model] = r
		model:GetAttributeChangedSignal("ActN"):Connect(function()
			r.act = model:GetAttribute("Act")
			r.actT = os.clock()
		end)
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
	if r.model then
		byModel[r.model] = nil
	end
	for _, list in pairs(r.built) do
		for _, m in ipairs(list) do
			m.part:Destroy()
		end
	end
end

-- a spell landed on this monster
function MonsterRig.hit(model)
	local r = model and byModel[model]
	if r then
		r.hitT = os.clock()
	end
end

local function swing(r, name, word, i, side, mv, t, ph, act, k)
	-- k: 0..1..0 over the attack
	if word == "legL" or word == "legR" or word == "armL" or word == "armR" then
		local sw = math.sin(ph)
		if r.quad then
			local s = (word == "legL" or word == "armR") and 1 or -1
			local x = sw * 0.75 * mv * s
			if act == "lunge" then
				x = (word == "legL" or word == "legR") and -1.1 * k or 0.9 * k
			end
			return CFrame.Angles(x, 0, 0)
		end
		if word == "legL" then
			return CFrame.Angles(sw * 0.7 * mv, 0, 0)
		elseif word == "legR" then
			return CFrame.Angles(-sw * 0.7 * mv, 0, 0)
		end
		local a = (word == "armL" and -sw or sw) * 0.6 * mv
		if act == "slam" or act == "special" then
			a = -2.8 * k
		elseif act == "strike" then
			a = word == "armR" and -2.6 * k or -0.6 * k
		elseif act == "shoot" then
			a = word == "armR" and -1.5 * k or -0.8 * k
		end
		return CFrame.Angles(a, 0, (word == "armL" and -0.08 or 0.08))
	elseif word == "legs" then
		local n = r.counts.legs or 4
		if n >= 6 then
			local p = ph * 1.6 + (i % 2) * math.pi + (i < n / 2 and 0 or math.pi * 0.5)
			return CFrame.Angles(math.cos(p) * 0.2 * mv, 0, math.sin(p) * 0.4 * mv * (side ~= 0 and side or 1))
		end
		return CFrame.Angles(math.sin(ph + (i % 2) * math.pi + (i >= 2 and math.pi * 0.5 or 0)) * 0.7 * mv, 0, 0)
	elseif word == "arms" or word == "arm" then
		local a = math.sin(ph + i * math.pi) * 0.4 * mv + math.sin(t * 2 + i) * 0.08
		if act then
			a = a - 2.2 * k
		end
		return CFrame.Angles(a, 0, 0)
	elseif word == "W" or word == "batw" or word == "wings" then
		local s = side ~= 0 and side or ((i % 2 == 0) and -1 or 1)
		local beat = math.sin(t * (r.counts.W and 7 or 10) + r.seed)
		return CFrame.Angles(0, 0, s * (0.15 + beat * 0.65))
	elseif word == "tail" or word == "segs" or word == "coil" or word == "strands" or word == "sp" or word == "strips" or word == "F" or word == "spikes" then
		local w = math.sin(t * 3.2 - i * 0.7 + r.seed) * (0.18 + 0.2 * mv)
		if word == "segs" then
			return CFrame.Angles(math.sin(t * 2.4 - i * 0.8) * 0.12, w, 0)
		end
		return CFrame.Angles(word == "strands" and w * 0.6 or 0, w, 0)
	elseif word == "head" then
		local x = math.sin(ph * 2) * 0.06 * mv + math.sin(t * 1.3 + r.seed) * 0.04
		if act then
			x = x + (act == "lunge" and -0.35 or 0.3) * k
		end
		return CFrame.Angles(x, math.sin(t * 0.7 + r.seed) * 0.12, math.sin(ph * 0.5) * 0.08)
	elseif word == "up" or word == "mouth" or word == "tongue" or word == "jaw" then
		return CFrame.Angles(-(0.05 + math.sin(t * 2) * 0.04 + (act and 0.6 * k or 0)), 0, 0)
	elseif word == "lo" then
		return CFrame.Angles(act and 0.45 * k or 0.04, 0, 0)
	elseif word == "ring" or word == "rings" or word == "rot" or word == "halo" or word == "orbs" or word == "cr" or word == "core" or word == "hub" or word == "pr" then
		local dir = (i % 2 == 0) and 1 or -1
		return CFrame.Angles(0, t * 1.8 * dir + i, word == "rings" and math.sin(t + i) * 0.4 or 0)
	elseif word == "roll" then
		return CFrame.Angles(t * 4 * mv, 0, 0)
	end
	return nil
end

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local camPos = camera.CFrame.Position
	for marker, r in pairs(rigs) do
		if not marker.Parent then
			MonsterRig.remove(marker)
		else
			local base = marker.CFrame
			local near = (base.Position - camPos).Magnitude < 320
			local speed = 0
			if r.root and r.root.Parent then
				local v = r.root.AssemblyLinearVelocity
				speed = Vector3.new(v.X, 0, v.Z).Magnitude
			end
			local maxSpeed = (r.hum and r.hum.WalkSpeed > 0) and r.hum.WalkSpeed or 12
			local mv = math.clamp(speed / maxSpeed, 0, 1)
			r.phase = r.phase + dt * ((speed / 3) * (r.heavy and 2.2 or 3.4) + 0.5)
			local ph, t = r.phase, now + r.seed
			local at = now - r.actT
			local act = at < 0.7 and r.act or nil
			local k = act and math.sin(math.clamp(at / 0.7, 0, 1) * math.pi) or 0
			local hk = math.max(0, 1 - (now - r.hitT) / 0.28)
			local cfs = {}
			local rootCF = base
			if near then
				local bob = math.abs(math.cos(ph)) * 0.06 * 3 * mv * r.scale * (r.heavy and 0.6 or 1)
				local lean = 0.1 * mv + (act == "lunge" and -0.25 * k or 0) + (act == "slam" and 0.3 * k or 0)
				rootCF = base * CFrame.new(0, bob + math.sin(t * 2) * 0.05 * r.scale, 0) * CFrame.Angles(lean - hk * 0.32, 0, math.sin(ph) * 0.045 * mv)
			end
			cfs.root = rootCF
			for _, p in ipairs(r.def.parts) do
				local cf
				if p.name == "root" then
					cf = rootCF
				else
					cf = (cfs[p.parent or "root"] or rootCF) * r.joints[p.name]
					if near then
						local word, i = category(p.name)
						local rot = swing(r, p.name, word, i, p.side, mv, t, ph, act, k)
						if rot then
							cf = cf * rot
						end
					end
				end
				cfs[p.name] = cf
				local list = r.built[p.name]
				if list then
					for _, m in ipairs(list) do
						m.part.CFrame = cf * m.offset
					end
				end
			end
		end
	end
end)

return MonsterRig
