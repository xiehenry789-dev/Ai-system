-- The comet shrine is shared by the server. Dropping in only requires hitting Aster.
-- The arena and attack zones are physical so late arrivals see the same warnings.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Rules = require(RS.Shared.StarRules)
local Levels = require(RS.Shared.Levels)
local Enemies = require(script.Parent.Enemies)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Magic = require(script.Parent.Magic)
local Progress = require(script.Parent.Progress)

local Starfall = {}
local C, V, M = Color3.fromRGB, Vector3.new, Enum.Material
local center, radius = Rules.Center, Rules.Radius
local teal, gold, blue = C(102, 248, 235), C(255, 201, 110), C(96, 175, 245)
local danger, deep, rim = C(255, 79, 103), C(43, 51, 83), C(177, 130, 62)
local field, prompt, heart, beacon, current
local nextStart, nextToggle = 0, setmetatable({}, {__mode = "k"})
local function planar(p, q)
	return Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude
end

local function disc(parent, pos, size, height, tint, material, alpha)
	return Util.cylinder(pos, height, size, { Parent = parent, Color = tint, Material = material, CastShadow = false,
		CanCollide = false, CanQuery = false, CanTouch = false, Transparency = alpha or 0 })
end

local function piece(cf, size, tint, material)
	return Util.part({ Parent = field, CFrame = cf, Size = size, Color = tint, Material = material,
		CanCollide = false, CanTouch = false, CanQuery = false })
end

local function decorate()
	field = Util.folder("Starfall", workspace)
	-- Three surfaces at different heights draw a brass rim and an inlaid compass rose.
	Util.cylinder(center - V(0, 3, 0), 2.45, radius + 2, { Parent = field, Color = deep, Material = M.Slate })
	Util.cylinder(center - V(0, 0.56, 0), 0.56, radius, { Parent = field, Color = C(53, 76, 100), Material = M.Slate })
	disc(field, center, radius, 0.04, rim, M.Metal)
	disc(field, center + V(0, 0.045, 0), radius - 0.9, 0.03, deep, M.Slate)
	disc(field, center + V(0, 0.08, 0), 12, 0.027, gold, M.Metal)
	disc(field, center + V(0, 0.11, 0), 11.6, 0.025, C(28, 64, 79), M.Slate)
	for k = 0, 15 do
		local axis = CFrame.new(center) * CFrame.Angles(0, math.pi * k / 8, 0)
		local long = k % 2 == 0
		piece(axis * CFrame.new(0, 0.135, 25), V(0.17, 0.046, long and 24 or 9), rim, M.Metal)
		piece(axis * CFrame.new(0, 0.16, long and 14 or 21) * CFrame.Angles(0, math.pi / 4, 0),
			V(1.6, 0.05, 1.6), long and teal or gold, M.Neon)
		if not long then
			local post = axis * CFrame.new(0, 0, radius + 1)
			piece(post * CFrame.new(0, 2, 0), V(2.6, 6, 2.6), deep, M.Slate)
			piece(post * CFrame.new(0, 5, 0), V(2.85, 0.45, 2.85), rim, M.Metal)
			piece(post * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.pi / 4), V(1.7, 1.7, 1.7), teal, M.Neon)
		end
	end
	local altar = Rules.Altar
	disc(field, altar, 3.2, 0.5, rim, M.Metal)
	disc(field, altar, 2.2, 1.5, deep, M.Slate)
	disc(field, altar + V(0, 1.5, 0), 2.4, 0.27, teal, M.Neon)
	heart = piece(CFrame.new(altar + V(0, 5.5, 0)) * CFrame.Angles(0, 0, math.pi / 4) * CFrame.Angles(0, math.pi / 4, 0),
		V(2.7, 2.7, 2.7), gold, M.Neon)
	heart.Name = "Comet"
	heart.Transparency = 0.1
	beacon = disc(field, altar + V(0, 2, 0), 0.33, 62, gold, M.Neon, 0.65)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = gold, 19, 2, heart
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(gold, teal)
	motes.LightEmission, motes.Speed, motes.Rate = 1, NumberRange.new(3, 8), 13
	motes.Lifetime, motes.Size = NumberRange.new(1, 2), NumberSequence.new(0.65, 0)
	motes.SpreadAngle, motes.Parent = Vector2.new(28, 28), heart
	prompt = Util.prompt(heart, "Call Aster", "Starfall · Lv 3", 0.55, 13)
end

local function inRing(p)
	local root, hum = Util.alive(p)
	if root and (p:GetAttribute("Level") or 1) >= Rules.Level and math.abs(root.Position.Y - center.Y) < 38
		and planar(root.Position, center) <= radius + 3 then
		return root, hum
	end
	return nil, nil
end

local function reward(p, elapsed)
	local wins = (p:GetAttribute("StarWins") or 0) + 1
	local old = p:GetAttribute("StarBest") or 0
	local ms = math.max(1, math.floor(elapsed * 1000 + 0.5))
	local record = old == 0 or ms < old
	if record then p:SetAttribute("StarBest", ms) end
	p:SetAttribute("StarWins", wins)
	local tier, title, color = Rules.tier(wins)
	local unlocked = tier > Rules.tier(wins - 1)
	Progress.addGold(p, wins == 1 and 60 or 18)
	Progress.addXP(p, wins == 1 and 150 or 46)
	Magic.give(p, "dust", 3, true)
	Magic.give(p, "frostbloom", 1, true)
	local prefix = record and "New best  ·  " or "Clear  ·  "
	local note = unlocked and (title .. " wings unlocked! Check your Bag.") or ("Win " .. wins .. "  ·  Best " .. Rules.bestText(p:GetAttribute("StarBest")))
	Net.notify(p, prefix .. Rules.bestText(ms), color, "banner")
	Net.notify(p, note, C(255, 240, 196), "banner2")
end

local function finish(round, victory)
	if current ~= round then return end
	current = nil
	local e = round.boss
	if round.zone then round.zone:Destroy() end
	if e and not e.dead then
		e.dead = true
		Enemies.all[e.model] = nil
		e.model:Destroy()
	end
	nextStart = os.clock() + (victory and Rules.Cooldown or 5)
	RS:SetAttribute("StarPhase", 0)
	RS:SetAttribute("StarHint", nil)
	heart.Color, beacon.Transparency = deep, 1
	Net.get("FX"):FireAllClients("burst", center + V(0, 7, 0), 13, victory and gold or blue, "light")
	for p, score in pairs(round.team) do
		if p.Parent then
			p:SetAttribute("InStarfall", nil)
			if victory and score > 0 and inRing(p) then
				reward(p, round.age)
			else
				Net.notify(p, victory and "Hit Aster and stay in the ring to earn the reward." or "The comet faded. Try again at the shrine.", blue)
			end
		end
	end
end

local function warning(round)
	round.turn = round.turn + 1
	round.boss.model:SetAttribute("Act","wind")
	round.boss.model:SetAttribute("WindT",1.2)
	round.boss.model:SetAttribute("ActN",round.turn*2)
	local shelter = round.turn % 3 == 0
	local zone = Instance.new("Folder")
	zone.Name, zone.Parent = "Warning", field
	round.zone, round.spots, round.shelter = zone, {}, shelter
	local extent = shelter and 13 or (round.phase == 2 and 10 or 8.5)
	local tint = shelter and teal or danger
	local duration = shelter and 3.4 or (round.phase == 2 and 1.25 or 1.65)
	round.extent, round.impact = extent, round.age + duration
	local function circle(flat)
		local spot = V(flat.X, center.Y + 0.24, flat.Z)
		for _, other in ipairs(round.spots) do
			if planar(spot, other) < extent then return end
		end
		table.insert(round.spots, spot)
		disc(zone, spot, extent, 0.06, tint, M.Neon, 0.59)
		local fill = disc(zone, spot + V(0, 0.065, 0), 0.3, 0.08, tint, M.Neon, 0.2)
		Tween:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Size = V(0.08, extent * 2, extent * 2)}):Play()
		if shelter then
			disc(zone, spot, 0.35, 26, teal, M.Neon, 0.2)
		else
			local shard = Util.ball(spot + V(0, 32, 0), 1.55, { Material = M.Neon, Color = gold, CanCollide = false, CanQuery = false, Parent = zone })
			Tween:Create(shard, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = spot }):Play()
		end
	end
	if shelter then
		circle(center + V(round.turn % 2 == 1 and 9 or -9, 0, 0))
	else
		for p in pairs(round.team) do
			local root = inRing(p)
			if root and #round.spots < 9 then circle(root.Position) end
		end
		if round.phase == 2 then
			for i = 1, 4 do
				local a = i * math.pi / 2 + round.turn
				circle(center + V(22 * math.cos(a), 0, 22 * math.sin(a)))
			end
		end
	end
	RS:SetAttribute("StarHint", shelter and "Get inside the cyan circle!" or "Move out of the red circles!")
end

local function impact(round)
	round.boss.model:SetAttribute("Act","special")
	round.boss.model:SetAttribute("ActN",round.turn*2+1)
	round.zone:Destroy()
	round.zone = nil
	for _, spot in ipairs(round.spots) do
		Net.get("FX"):FireAllClients("ring", spot, round.extent, round.shelter and teal or danger, "arcane")
	end
	for p in pairs(round.team) do
		local root, hum = inRing(p)
		if root then
			local inside = false
			for _, spot in ipairs(round.spots) do
				if planar(root.Position, spot) <= round.extent then
					inside = true
					break
				end
			end
			if inside ~= round.shelter then
				Enemies.strike(round.boss,hum, hum.MaxHealth * (round.shelter and 0.24 or 0.16))
			elseif round.shelter then
				hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * 0.13)
			end
		end
	end
	round.attackAt = round.age + (round.phase == 2 and 1.4 or 2.15)
	RS:SetAttribute("StarHint", nil)
end

local function begin(p)
	if current or os.clock() < nextStart or not prompt.Enabled then return end
	local root = Util.alive(p)
	if not root or (root.Position - heart.Position).Magnitude > 16 then return end
	if not inRing(p) then
		Net.notify(p, "Reach level 3 and step inside the ring to call Aster.", gold)
		return
	end
	local def = { id = "aster", name = Rules.Name, mesh = "griffin", color = gold, scale = 2.45, hp = 1020,
		damage = 0, speed = 0, aggro = 90, fly = 4, range = 0, style = "ranged", boss = true, weak = "frost" }
	local e = Enemies.spawn("aster", center, center, def, Rules.Level)
	local round = { age = 0, phase = 1, attackAt = 3, turn = 0, team = { [p] = 0 }, count = 1, boss = e, idle = 0 }
	current = round
	e.scripted = true
	e.root.Anchored, e.root.CanCollide = true, false
	e.root.CFrame = CFrame.lookAt(center + V(0, 11, 0), Rules.Altar + V(0, 11, 0))
	e.model:SetAttribute("Starfall", true)
	e.onDefeat = function() finish(round, true) end
	e.filterDamage = function(who, amount, periodic)
		if current ~= round or not who or not inRing(who) then return 0 end
		if round.team[who] == nil then
			round.team[who] = 0
			who:SetAttribute("InStarfall", true)
		end
		-- Allow friends of different levels to play together. Keep spell ranks and combos meaningful.
		local base = amount / Levels.power(who:GetAttribute("Level") or 1)
		local damage = math.min(periodic and 12 or 90, base) / (1 + 0.54 * (round.count - 1))
		round.team[who] = round.team[who] + damage
		return damage
	end
	p:SetAttribute("InStarfall", true)
	prompt.Enabled = false
	heart.Color, beacon.Transparency = teal, 1
	RS:SetAttribute("StarPhase", 1)
	RS:SetAttribute("StarTime", Rules.Seconds)
	RS:SetAttribute("StarHP", 1000)
	RS:SetAttribute("StarTeam", 1)
	Net.get("FX"):FireAllClients("burst", e.root.Position, 12, teal, "arcane")
end

local function tickRound(round, dt)
	local e = round.boss
	if e.dead or not e.root.Parent then
		finish(round, false)
		return
	end
	round.age = round.age + dt
	local n, facing = 0, nil
	for p in pairs(round.team) do
		local root = inRing(p)
		if root then
			n = n + 1
			facing = facing or root.Position
		elseif p.Parent == nil then
			round.team[p] = nil
		else
			local char = p.Character
			local body = char and char:FindFirstChild("HumanoidRootPart")
			if not body or (body.Position - center).Magnitude > radius + 32 then
				p:SetAttribute("InStarfall", nil)
				round.team[p] = nil
			end
		end
	end
	round.count = math.max(1, n)
	round.idle = n > 0 and 0 or round.idle + dt
	if round.idle > 5 or round.age >= Rules.Seconds then
		finish(round, false)
		return
	end
	local hp = e.hum.Health / e.hum.MaxHealth
	if hp <= 0.5 and round.phase == 1 then
		round.phase = 2
		RS:SetAttribute("StarPhase", 2)
		Net.get("FX"):FireAllClients("burst", e.root.Position, 10, gold, "light")
	end
	local t = round.age
	local at = center + V(9 * math.sin(t * 0.56), 11 + 1.25 * math.sin(t * 1.5), (round.phase == 1 and 4 or 10) * math.cos(t * 0.67))
	local look = facing or Rules.Altar
	if planar(at, look) > 0.01 then e.root.CFrame = CFrame.lookAt(at, V(look.X, at.Y, look.Z)) end
	RS:SetAttribute("StarTime", math.ceil(Rules.Seconds - t))
	RS:SetAttribute("StarTeam", n)
	RS:SetAttribute("StarHP", math.max(0, math.floor(hp * 1000 + 0.5)))
	if round.zone then
		if t >= round.impact then impact(round) end
	elseif t >= round.attackAt then
		warning(round)
	end
end

function Starfall.start()
	decorate()
	RS:SetAttribute("StarPhase", 0)
	prompt.Triggered:Connect(begin)
	Players.PlayerRemoving:Connect(function(p)
		if current then current.team[p] = nil end
	end)
	Net.get("Act").OnServerEvent:Connect(function(p, action, choice)
		if action ~= "stars" or (p:GetAttribute("StarWins") or 0) == 0 or not Util.alive(p) then return end
		if (nextToggle[p] or 0) > os.clock() then return end
		if choice ~= nil then
			if type(choice) ~= "number" or choice ~= math.floor(choice) or choice < 0 or choice > 3 then return end
			if choice > 0 and (p:GetAttribute("StarWins") or 0) < Rules.Milestones[choice] then return end
			p:SetAttribute("StarStyle", choice)
			p:SetAttribute("HideStars", false)
		else
			p:SetAttribute("HideStars", not p:GetAttribute("HideStars"))
		end
		nextToggle[p] = os.clock() + 0.18
	end)
	local acc = 0
	Run.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < 0.066 then return end
		local delta = acc
		acc = 0
		if current then
			tickRound(current, delta)
		elseif not prompt.Enabled then
			local remaining = math.max(0, math.ceil(nextStart - os.clock()))
			RS:SetAttribute("StarTime", remaining)
			if remaining == 0 then
				prompt.Enabled, heart.Color, beacon.Transparency = true, gold, 0.65
			end
		end
	end)
end

return Starfall
