-- The ruins of the old world, raised in every realm from ordinary parts in that realm's stone:
-- walled forts with towers you can climb, crypts, lone watchtowers, fallen giants' statues,
-- broken colonnades and standing-stone circles, each with something guarding it and something
-- worth finding. And in each realm one great foe waits in a ring of stone behind a wall of mist.
-- Step through the mist and it closes behind you; it opens again when one of you falls.
-- Sites are picked the same way every time (a fixed seed), on flat dry ground, clear of villages.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Enemies = require(script.Parent.Enemies)
local Rest = require(script.Parent.Rest)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local Levels = require(Shared:WaitForChild("Levels"))
local Config = require(Shared:WaitForChild("Config"))
local W = require(Shared:WaitForChild("WorldData"))

local Ruins = { sites = {}, foes = {}, onFoeFelled = nil, onLoot = nil }
local C = Color3.fromRGB
local M = Enum.Material

-- each realm's stone: walls, trim, the glow of its fires, its banners
local STONE = {
	light = { M.Cobblestone, C(150, 146, 136), C(118, 112, 100), C(255, 190, 110), C(120, 40, 40) },
	frost = { M.Slate, C(176, 186, 200), C(132, 144, 162), C(150, 210, 255), C(60, 90, 140) },
	poison = { M.Cobblestone, C(98, 108, 92), C(70, 80, 66), C(150, 255, 140), C(60, 80, 40) },
	nature = { M.Sandstone, C(214, 190, 146), C(176, 150, 108), C(255, 200, 110), C(150, 60, 40) },
	fire = { M.Basalt, C(76, 66, 64), C(54, 46, 46), C(255, 120, 50), C(140, 30, 20) },
	arcane = { M.Marble, C(214, 220, 222), C(150, 176, 186), C(120, 240, 230), C(40, 90, 110) },
	wind = { M.Marble, C(232, 232, 236), C(190, 196, 210), C(255, 236, 160), C(70, 70, 140) },
}

-- the great foes, one per realm (original to this game)
local FOES = {
	{ name = "Gorrowmaw, the Rootbound", title = "Elder of the Drowned Orchard", mesh = "oakheart", scale = 2.3, color = C(140, 200, 90), adds = { "slime", "slime" } },
	{ name = "Isveil, the Frost That Remembers", title = "Last Keeper of the White Silence", mesh = "icegolem", scale = 2.4, color = C(150, 215, 255), adds = { "wolf", "wolf" } },
	{ name = "The Drowned Abbot", title = "Who Prays Beneath the Fen", mesh = "bog", scale = 2.6, color = C(150, 255, 120), adds = {} },
	{ name = "Khepra, Mother of Dunes", title = "Queen Beneath the Sand", mesh = "scorpion", scale = 3.0, color = C(255, 200, 90), adds = {} },
	{ name = "Ignavar, the Furnace Knight", title = "Oathbound to a Dead Fire", mesh = "magmagolem", scale = 2.4, color = C(255, 110, 40), adds = {} },
	{ name = "Orrin Deepcrown", title = "Tyrant of the Drowned Reef", mesh = "seabrute", scale = 2.4, color = C(90, 220, 220), adds = {} },
	{ name = "Aurex, the Storm-Crowned", title = "Warden of the Highest Gate", mesh = "sentinel", scale = 2.6, color = C(255, 230, 130), adds = {} },
}

-- ── building blocks ──
local folder
local function P(f, size, cf, mat, color, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Material = mat
	p.Color = color
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = f
	return p
end

local function cyl(f, cf, h, d, mat, color, props)
	-- an upright cylinder centred on cf
	local p = P(f, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), mat, color, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function fire(f, cf, glow)
	local bowl = cyl(f, cf, 1.2, 3.2, M.Metal, C(60, 56, 52))
	local flame = P(f, Vector3.new(1.6, 2.2, 1.6), cf * CFrame.new(0, 1.6, 0), M.Neon, glow, { CanCollide = false, Transparency = 0.15 })
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 22
	light.Brightness = 2
	light.Shadows = false
	light.Parent = flame
	local fl = Instance.new("Fire")
	fl.Heat = 6
	fl.Size = 4
	fl.Color = glow
	fl.SecondaryColor = C(255, 240, 200)
	fl.Parent = flame
	return bowl
end

-- a wall from a to b (on the ground), crumbling along its top, with gaps where it has fallen
local function wall(f, rng, a, b, h, thick, st)
	local d = b - a
	local len = d.Magnitude
	local n = math.max(1, math.floor(len / 7))
	local step = len / n
	local dir = d.Unit
	for i = 0, n - 1 do
		if rng:NextNumber() > 0.12 then
			local c = a + dir * (step * (i + 0.5))
			local hh = h * (rng:NextNumber() < 0.3 and rng:NextNumber(0.35, 0.8) or rng:NextNumber(0.9, 1))
			local g = Ground.h(c.X, c.Z)
			local base = math.min(g, c.Y) - 3
			local top = c.Y + hh
			P(f, Vector3.new(thick, top - base, step + 0.1), CFrame.lookAt(Vector3.new(c.X, (top + base) / 2, c.Z), Vector3.new(c.X, (top + base) / 2, c.Z) + dir) , st[1], st[2])
			-- a band of darker stone along the top
			if hh > h * 0.85 then
				P(f, Vector3.new(thick + 0.6, 1, step + 0.1), CFrame.lookAt(Vector3.new(c.X, top - 0.5, c.Z), Vector3.new(c.X, top - 0.5, c.Z) + dir), st[1], st[3])
			end
		end
	end
end

-- a round tower with stairs winding up inside to a walled top; returns the top
local function tower(f, rng, base, r, h, st)
	local g = base.Y
	local sides = 10
	for i = 0, sides - 1 do
		local a = i / sides * math.pi * 2
		if i ~= 0 then -- the doorway faces +X
			local c = base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local hh = h * (rng:NextNumber() < 0.25 and rng:NextNumber(0.7, 0.95) or 1)
			P(f, Vector3.new(2, hh + 4, 2 * math.pi * r / sides + 0.4), CFrame.new(c.X, g + (hh - 4) / 2, c.Z) * CFrame.Angles(0, -a, 0), st[1], st[2])
		else
			local c = base + Vector3.new(r, 0, 0)
			P(f, Vector3.new(2, h - 11, 2 * math.pi * r / sides + 0.4), CFrame.new(c.X, g + 11 + (h - 11) / 2, c.Z), st[1], st[2])
		end
	end
	-- a pillar in the middle with steps round it, all the way up
	cyl(f, CFrame.new(base + Vector3.new(0, h / 2, 0)), h, 3, st[1], st[3])
	local rise, steps = 1.1, math.floor(h / 1.1)
	for k = 1, steps do
		local a = k * 0.42
		local c = base + Vector3.new(math.cos(a) * (r * 0.5 + 0.6), k * rise, math.sin(a) * (r * 0.5 + 0.6))
		P(f, Vector3.new(r - 2.2, 0.8, 3.4), CFrame.new(c) * CFrame.Angles(0, -a, 0), st[1], st[3])
	end
	-- the top: a floor with a hole the stairs come up through, and battlements
	local top = base + Vector3.new(0, h, 0)
	P(f, Vector3.new(r * 2 - 1, 1, r - 1.6), CFrame.new(top + Vector3.new(0, 0, -(r * 0.5 + 0.8))), st[1], st[3])
	P(f, Vector3.new(r - 1.6, 1, r + 1.6), CFrame.new(top + Vector3.new(-(r * 0.5 + 0.8), 0, r * 0.4)), st[1], st[3])
	for i = 0, 15 do
		if i % 2 == 0 then
			local a = i / 16 * math.pi * 2
			P(f, Vector3.new(2, 3, 2.2), CFrame.new(top + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r)) * CFrame.Angles(0, -a, 0), st[1], st[2])
		end
	end
	return top + Vector3.new(0, 0.5, 0)
end

-- a chest with something in it; it fills again after a while
local function chest(f, cf, level, st, label)
	local box = P(f, Vector3.new(4, 2.6, 2.6), cf * CFrame.new(0, 1.3, 0), M.Wood, C(110, 70, 40))
	P(f, Vector3.new(4.2, 0.5, 2.8), cf * CFrame.new(0, 2.7, 0), M.Metal, C(200, 170, 90))
	local glow = P(f, Vector3.new(1, 1, 1), cf * CFrame.new(0, 3.4, 0), M.Neon, st[4], { CanCollide = false, Transparency = 0.4, Shape = Enum.PartType.Ball })
	local taken = setmetatable({}, { __mode = "k" })
	local prompt = Util.prompt(box, "Open", label or "Old chest", 0.5, 10)
	prompt.Triggered:Connect(function(player)
		if taken[player] and os.clock() < taken[player] then
			Net.notify(player, "Empty. Come back later.", C(200, 190, 170))
			return
		end
		taken[player] = os.clock() + 600
		if Ruins.onLoot then
			Ruins.onLoot(player, level, box.Position)
		end
	end)
	return box, glow
end

-- a resting fire: rest here to heal and refill your flasks, and rise here when you fall
local function restFire(f, pos, name, st)
	local i = Rest.addSite(name, pos)
	P(f, Vector3.new(6, 0.6, 6), CFrame.new(pos + Vector3.new(0, 0.3, 0)), st[1], st[3])
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		P(f, Vector3.new(0.6, 0.6, 3.2), CFrame.new(pos + Vector3.new(math.cos(a) * 0.9, 0.9, math.sin(a) * 0.9)) * CFrame.Angles(0.5, a, 0), M.Wood, C(70, 50, 36))
	end
	local flame = P(f, Vector3.new(1.4, 1.8, 1.4), CFrame.new(pos + Vector3.new(0, 1.8, 0)), M.Neon, C(255, 200, 110), { CanCollide = false, Transparency = 0.2, Shape = Enum.PartType.Ball })
	local light = Instance.new("PointLight")
	light.Color = C(255, 190, 110)
	light.Range = 18
	light.Brightness = 1.6
	light.Parent = flame
	local fl = Instance.new("Fire")
	fl.Size = 3
	fl.Heat = 4
	fl.Color = C(255, 170, 80)
	fl.SecondaryColor = C(255, 240, 200)
	fl.Parent = flame
	Util.prompt(flame, "Rest", name, 0.6, 10).Triggered:Connect(function(player)
		Rest.rest(player, i)
	end)
	return i
end

-- monsters of the realm (the kinds its own camps have)
local kindsOf = {}
local function realmKinds(ri)
	if kindsOf[ri] then
		return kindsOf[ri]
	end
	local list, seen = {}, {}
	for _, c in ipairs(W.camps) do
		if (Ground.realmAt(c.pos.X, c.pos.Z) or 1) == ri then
			for _, t in ipairs(c.crew) do
				local k = Config.kindOf(t)
				if Config.Enemies[k] and not seen[k] and k ~= "king" then
					seen[k] = true
					table.insert(list, k)
				end
			end
		end
	end
	if #list == 0 then
		list = { "slime", "wolf" }
	end
	kindsOf[ri] = list
	return list
end

local function guards(ri, rng, center, n, radius, t, name)
	local kinds = realmKinds(ri)
	local crew = {}
	for i = 1, n do
		crew[i] = kinds[rng:NextInteger(1, #kinds)]
	end
	return Enemies.camp(crew[1], center, n, radius, { crew = crew, name = name, level = Levels.inBand(ri, t) })
end

-- ── the kinds of ruin ──
local BUILD = {}

function BUILD.fort(f, rng, c, ri, st, name)
	local half = 34
	local corners = { Vector3.new(-half, 0, -half), Vector3.new(half, 0, -half), Vector3.new(half, 0, half), Vector3.new(-half, 0, half) }
	local yaw = rng:NextNumber(0, math.pi * 2)
	local rot = CFrame.Angles(0, yaw, 0)
	local function at(v)
		local p = c + rot:VectorToWorldSpace(v)
		return Vector3.new(p.X, c.Y, p.Z)
	end
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		if i == 1 then
			-- the gate: two walls either side of an arch
			local mid = (a + b) / 2
			wall(f, rng, at(a), at(mid - Vector3.new(7, 0, 0)), 16, 4, st)
			wall(f, rng, at(mid + Vector3.new(7, 0, 0)), at(b), 16, 4, st)
			local g1, g2 = at(mid - Vector3.new(7.5, 0, 0)), at(mid + Vector3.new(7.5, 0, 0))
			for _, g in ipairs({ g1, g2 }) do
				P(f, Vector3.new(5, 24, 5), CFrame.new(g + Vector3.new(0, 9, 0)) * rot, st[1], st[3])
			end
			P(f, Vector3.new(20, 4, 5), CFrame.new((g1 + g2) / 2 + Vector3.new(0, 19, 0)) * rot, st[1], st[3])
			-- banners either side of the gate
			for _, g in ipairs({ g1, g2 }) do
				P(f, Vector3.new(3.4, 9, 0.2), CFrame.new(g + Vector3.new(0, 12, 0) + rot:VectorToWorldSpace(Vector3.new(0, 0, -2.7))) * rot, M.Fabric, st[5], { CanCollide = false })
			end
		else
			wall(f, rng, at(a), at(b), 16, 4, st)
		end
	end
	for i = 1, 4 do
		local p = at(corners[i])
		local top = tower(f, rng, Vector3.new(p.X, c.Y, p.Z), 7, i % 2 == 0 and 34 or 26, st)
		if i == 3 then
			chest(f, CFrame.new(top + Vector3.new(0, 0, -4)), Levels.inBand(ri, 0.7), st, "Tower chest")
		end
	end
	-- the keep: a broken hall in the middle with the fort's treasure
	local k = at(Vector3.new(0, 0, 8))
	P(f, Vector3.new(30, 1.2, 22), CFrame.new(k + Vector3.new(0, 0.4, 0)) * rot, st[1], st[3])
	for _, sx in ipairs({ -1, 1 }) do
		P(f, Vector3.new(2.5, 14, 22), CFrame.new(k + rot:VectorToWorldSpace(Vector3.new(sx * 14, 7, 0))) * rot, st[1], st[2])
	end
	P(f, Vector3.new(30, 14, 2.5), CFrame.new(k + rot:VectorToWorldSpace(Vector3.new(0, 7, 10))) * rot, st[1], st[2])
	for _, sx in ipairs({ -1, 1 }) do
		fire(f, CFrame.new(k + rot:VectorToWorldSpace(Vector3.new(sx * 9, 1, -8))), st[4])
	end
	chest(f, CFrame.new(k + rot:VectorToWorldSpace(Vector3.new(0, 1, 6))) * rot, Levels.inBand(ri, 0.75), st, name .. " hoard")
	guards(ri, rng, at(Vector3.new(0, 0, -8)), 4, 12, 0.6, name)
	restFire(f, at(Vector3.new(0, 0, -half - 16)), name .. " gate", st)
end

function BUILD.crypt(f, rng, c, ri, st, name)
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local function at(x, y, z)
		return CFrame.new(c + rot:VectorToWorldSpace(Vector3.new(x, y, z))) * rot
	end
	-- a stepped platform, a pillared porch, a closed hall with a pitched roof
	P(f, Vector3.new(30, 4, 40), at(0, -1, 0), st[1], st[3])
	P(f, Vector3.new(26, 2, 36), at(0, 1.5, 0), st[1], st[2])
	for _, sx in ipairs({ -1, 1 }) do
		P(f, Vector3.new(2, 18, 26), at(sx * 11, 11, 3), st[1], st[2])
		for z = -14, -6, 8 do
			cyl(f, at(sx * 10, 11, z), 18, 2.6, st[1], st[3])
		end
		local roof = P(f, Vector3.new(15, 1.6, 40), at(sx * 6.2, 22.5, -1) * CFrame.Angles(0, 0, sx * -0.5), st[1], st[3])
		roof.Material = M.Slate
	end
	P(f, Vector3.new(24, 18, 2), at(0, 11, 16), st[1], st[2])
	-- the door wall, with a doorway
	for _, sx in ipairs({ -1, 1 }) do
		P(f, Vector3.new(7, 18, 2), at(sx * 7.5, 11, -10), st[1], st[2])
	end
	P(f, Vector3.new(8, 6, 2), at(0, 17, -10), st[1], st[2])
	-- the tomb inside
	P(f, Vector3.new(6, 3.4, 11), at(0, 4.2, 6), st[1], st[3])
	P(f, Vector3.new(6.6, 0.8, 11.6), at(0, 6.2, 6), st[1], st[2])
	fire(f, at(-8, 3, 10), st[4])
	fire(f, at(8, 3, 10), st[4])
	chest(f, at(0, 2.5, 13), Levels.inBand(ri, 0.65), st, "Tomb offering")
	guards(ri, rng, c + rot:VectorToWorldSpace(Vector3.new(0, 0, -30)), 3, 8, 0.5, name)
end

function BUILD.watchtower(f, rng, c, ri, st, name)
	local top = tower(f, rng, c, 8, rng:NextInteger(36, 48), st)
	chest(f, CFrame.new(top + Vector3.new(0, 0, -5)), Levels.inBand(ri, 0.55), st, "Lookout's cache")
	fire(f, CFrame.new(top + Vector3.new(-4, 0.6, 2)), st[4])
	if rng:NextNumber() < 0.6 then
		guards(ri, rng, c + Vector3.new(-18, 0, 0), 2, 6, 0.4, name)
	end
end

function BUILD.statue(f, rng, c, ri, st, name)
	-- a giant warrior on a plinth, broken: one leg still standing, the rest fallen in the grass
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local function at(x, y, z)
		return CFrame.new(c + rot:VectorToWorldSpace(Vector3.new(x, y, z))) * rot
	end
	P(f, Vector3.new(20, 8, 20), at(0, 2, 0), st[1], st[3])
	P(f, Vector3.new(16, 2, 16), at(0, 7, 0), st[1], st[2])
	P(f, Vector3.new(4.5, 18, 5), at(-3, 17, 0), st[1], st[2])
	P(f, Vector3.new(4.5, 7, 5), at(3, 11.5, 0) * CFrame.Angles(0.15, 0, -0.1), st[1], st[2])
	-- the fallen body, the head, the sword
	P(f, Vector3.new(11, 15, 6), at(14, 3, 12) * CFrame.Angles(math.pi / 2 - 0.15, 0.4, 0), st[1], st[2])
	local head = P(f, Vector3.new(6.5, 7, 6.5), at(-13, 3, 16) * CFrame.Angles(0.4, 0.7, 0.3), st[1], st[2])
	head.Shape = Enum.PartType.Ball
	P(f, Vector3.new(2, 34, 0.8), at(-10, 12, -8) * CFrame.Angles(0.12, 0.3, 0.18), M.Metal, C(120, 120, 126))
	P(f, Vector3.new(9, 1.2, 1.6), at(-10.3, 26, -6.4) * CFrame.Angles(0.12, 0.3, 0.18), M.Metal, C(150, 130, 80))
	fire(f, at(0, 8.6, 6), st[4])
	if rng:NextNumber() < 0.5 then
		chest(f, at(6, 8, -4), Levels.inBand(ri, 0.45), st, "Offering")
	end
end

function BUILD.colonnade(f, rng, c, ri, st, name)
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	for i = -3, 3 do
		local x = i * 12
		local p = c + rot:VectorToWorldSpace(Vector3.new(x, 0, 0))
		local g = Ground.h(p.X, p.Z)
		for _, sz in ipairs({ -6, 6 }) do
			local q = c + rot:VectorToWorldSpace(Vector3.new(x, 0, sz))
			local h = rng:NextNumber() < 0.3 and rng:NextNumber(4, 12) or 20
			cyl(f, CFrame.new(Vector3.new(q.X, g + h / 2 - 2, q.Z)), h + 4, 3, st[1], st[2])
			if h < 20 and rng:NextNumber() < 0.6 then
				local fallen = CFrame.new(q + Vector3.new(rng:NextNumber(-6, 6), 0, 0)) * CFrame.new(0, g - q.Y + 1.5, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), math.pi / 2)
				cyl(f, fallen, 12, 3, st[1], st[2])
			end
		end
		if rng:NextNumber() < 0.6 then
			P(f, Vector3.new(3, 2.4, 15), CFrame.new(Vector3.new(p.X, g + 19, p.Z)) * rot, st[1], st[3])
		end
	end
	if rng:NextNumber() < 0.5 then
		guards(ri, rng, c, 3, 9, 0.35, name)
	end
end

function BUILD.circle(f, rng, c, ri, st, name)
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * 18, 0, math.sin(a) * 18)
		local g = Ground.h(p.X, p.Z)
		local h = rng:NextNumber(9, 15)
		P(f, Vector3.new(3.4, h + 4, 2.2), CFrame.new(Vector3.new(p.X, g + h / 2 - 2, p.Z)) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), -a, rng:NextNumber(-0.06, 0.06)), st[1], st[3])
	end
	P(f, Vector3.new(3.4, 22, 3.4), CFrame.new(c + Vector3.new(0, 9, 0)) * CFrame.Angles(0, math.pi / 4, 0), st[1], st[2])
	local rune = P(f, Vector3.new(2.2, 2.2, 2.2), CFrame.new(c + Vector3.new(0, 22, 0)) * CFrame.Angles(math.pi / 4, math.pi / 4, 0), M.Neon, st[4], { CanCollide = false, Transparency = 0.2 })
	local light = Instance.new("PointLight")
	light.Color = st[4]
	light.Range = 26
	light.Parent = rune
	chest(f, CFrame.new(c + Vector3.new(4, 0, 4)), Levels.inBand(ri, 0.5), st, "Stone circle")
end

-- ── the arena of a great foe ──
local function arena(f, rng, c, ri, st, def)
	local R = 58
	local g = c.Y
	-- a stone floor, ringed with broken pillars and fires
	cyl(f, CFrame.new(c + Vector3.new(0, -4, 0)), 9, R * 2 + 6, st[1], st[3])
	cyl(f, CFrame.new(c + Vector3.new(0, 0.3, 0)), 0.6, R * 1.2, st[1], st[2])
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * (R + 4), 0, math.sin(a) * (R + 4))
		local h = rng:NextNumber() < 0.35 and rng:NextNumber(5, 14) or 26
		P(f, Vector3.new(5, h + 6, 5), CFrame.new(Vector3.new(p.X, g + h / 2 - 3, p.Z)) * CFrame.Angles(0, -a, 0), st[1], st[2])
		if i % 2 == 0 then
			fire(f, CFrame.new(c + Vector3.new(math.cos(a + 0.22) * (R - 2), 1, math.sin(a + 0.22) * (R - 2))), st[4])
		end
	end
	-- the mist: you can walk into it until a fight begins; then it holds
	local mist = {}
	local n = 28
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * (R + 1), 14, math.sin(a) * (R + 1))
		mist[#mist + 1] = P(f, Vector3.new(1, 34, 2 * math.pi * (R + 1) / n + 0.5), CFrame.new(p) * CFrame.Angles(0, -a, 0), M.ForceField, C(255, 236, 190),
			{ CanCollide = false, CanQuery = false, Transparency = 0.35, CastShadow = false })
	end
	-- a resting fire outside, by the way in
	local out = c + Vector3.new(R + 22, 0, 0)
	restFire(f, Vector3.new(out.X, Ground.h(out.X, out.Z), out.Z), def.name:match("^[^,]+") .. "'s threshold", st)
	local foe = { def = def, center = c, radius = R, mist = mist, realm = ri, fighters = {}, e = nil }
	table.insert(Ruins.foes, foe)
	return foe
end

-- ── where things go ──
local function flatAt(x, z, r)
	local h0 = Ground.h(x, z)
	local lo, hi = h0, h0
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local h = Ground.h(x + math.cos(a) * r, z + math.sin(a) * r)
		lo, hi = math.min(lo, h), math.max(hi, h)
	end
	return hi - lo, h0, lo
end

local trial = require(Shared.StarRules)
local Atlas = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Atlas"))
local function clear(p, r, ri)
	if Atlas.near(p.X,p.Z,r+25) then return false end
	if ri == 1 and (p - trial.Center).Magnitude < r + trial.Radius + 24 then return false end
	local x, z = p.X, p.Z
	local ox, oz, i = Ground.toOriginal(x, z)
	if i ~= ri then
		return false
	end
	local owner, margin = Ground.assign(ox / 3, oz / 3)
	if owner ~= ri or (ri > 1 and margin < 0.25) then
		return false
	end
	if ri == 1 and Vector3.new(x, 0, z).Magnitude > 860 then
		return false
	end
	for _, v in ipairs(W.villages) do
		if (Vector3.new(v.pos.X - x, 0, v.pos.Z - z)).Magnitude < v.r * 2.2 + r + 30 then
			return false
		end
	end
	for _, w in ipairs(W.ways) do
		if (Vector3.new(w.pos.X - x, 0, w.pos.Z - z)).Magnitude < r + 50 then
			return false
		end
	end
	for _, c in ipairs(W.camps) do
		if (Vector3.new(c.pos.X - x, 0, c.pos.Z - z)).Magnitude < r + 30 then
			return false
		end
	end
	local rr = Ground.realms[ri]
	for _, q in ipairs({ rr.arrive, rr.portal }) do
		if q and (Vector3.new(q.X - x, 0, q.Z - z)).Magnitude < r + 90 then
			return false
		end
	end
	if ri == 1 and Vector3.new(x, 0, z).Magnitude < 240 + r then
		return false -- the meadow round the tower stays as it was
	end
	for _, s in ipairs(Ruins.sites) do
		if (Vector3.new(s.pos.X - x, 0, s.pos.Z - z)).Magnitude < s.r + r + 120 then
			return false
		end
	end
	return true
end

local function find(rng, ri, r, maxSlope)
	local rr = Ground.realms[ri]
	local b, o = rr.bbox, rr.offset
	if ri==1 then b={-960,960,-960,960} end
	for _ = 1, 500 do
		local x = rng:NextNumber(b[1], b[2]) + o.X
		local z = rng:NextNumber(b[3], b[4]) + o.Z
		local p = Vector3.new(x, 0, z)
		if clear(p, r, ri) then
			local slope, h0, lo = flatAt(x, z, r)
			local wet = math.max(Ground.WATER_Y, Ground.SEA_Y, Ground.SWAMP_Y) + o.Y + 2.5
			if slope < maxSlope and lo > wet then
				return Vector3.new(x, h0, z)
			end
		end
	end
	return nil
end

local PLAN = { { "fort", 46, 9 }, { "crypt", 24, 7 }, { "watchtower", 10, 6 }, { "watchtower", 10, 6 }, { "statue", 18, 7 }, { "colonnade", 40, 8 }, { "circle", 20, 6 } }
local NAMES = {
	fort = { "Fort", "Keep", "Bastion", "Hold" }, crypt = { "Crypt", "Mausoleum", "Ossuary", "Tomb" }, watchtower = { "Watchtower", "Lookout", "Spire" },
	statue = { "Fallen Colossus", "Broken Sentinel", "Toppled King" }, colonnade = { "Colonnade", "Old Arcade", "Ruined Cloister" }, circle = { "Standing Stones", "Ring of Elders", "Hollow Circle" },
}
local PREFIX = { "Ash", "Grey", "Thorn", "Morrow", "Gloam", "Raven", "Hollow", "Ember", "Frost", "Silent", "Weeping", "Sunken", "Iron", "Pale", "Wyrm", "Lost" }

function Ruins.build()
	folder = Util.folder("Ruins", workspace)
	local rng = Random.new(4242)
	local used = {}
	for ri = 1, #Ground.realms do
		local realm = Ground.realms[ri]
		local st = STONE[realm.element] or STONE.light
		-- the great foe first: it needs the most room
		local c = find(rng, ri, 72, 12)
		if c then
			local f = Util.folder("Arena " .. ri, folder)
			local base = FOES[ri] or FOES[1]
			local level = Levels.inBand(ri, 1)
			local def = {
				id = "foe" .. ri, foe = ri, name = base.name, title = base.title, mesh = base.mesh, scale = base.scale, color = base.color, boss = true,
				hp = 4200, damage = 24, speed = 15, range = 16, aggro = 120, style = "melee", level = level,
				abilities = { "marks", "sweep", "line", "nova" }, adds = base.adds,
			}
			if #def.adds > 0 then
				table.insert(def.abilities, "summon")
			end
			local ok, err = pcall(arena, f, rng, c, ri, st, def)
			if not ok then
				warn("[Wizard Meadow] arena " .. ri .. " failed: " .. tostring(err))
			end
			table.insert(Ruins.sites, { kind = "arena", pos = c, r = 72, realm = ri, name = def.name })
		end
		for _, plan in ipairs(PLAN) do
			local kind, r, slope = plan[1], plan[2], plan[3]
			local p = find(rng, ri, r, slope)
			if p then
				local list = NAMES[kind]
				local name
				for _ = 1, 20 do
					name = PREFIX[rng:NextInteger(1, #PREFIX)] .. " " .. list[rng:NextInteger(1, #list)]
					if not used[name] then
						break
					end
				end
				used[name] = true
				local f = Instance.new("Folder")
				f.Name = name
				f.Parent = folder
				local ok, err = pcall(BUILD[kind], f, rng, p, ri, st, name)
				if not ok then
					warn("[Wizard Meadow] ruin " .. name .. " failed: " .. tostring(err))
				end
				table.insert(Ruins.sites, { kind = kind, pos = p, r = r, realm = ri, name = name })
			end
		end
	end
	ReplicatedStorage:SetAttribute("RuinCount", #Ruins.sites)
	Rest.ready = true
	-- for the world map
	local list = {}
	for _, site in ipairs(Ruins.sites) do
		table.insert(list, { site.name, math.floor(site.pos.X), math.floor(site.pos.Z), site.kind })
	end
	pcall(function()
		ReplicatedStorage:SetAttribute("Ruins", game:GetService("HttpService"):JSONEncode(list))
	end)
end

-- ── the fights ──
local function setMist(foe, closed)
	for _, m in ipairs(foe.mist) do
		m.CanCollide = closed
		m.Transparency = closed and 0.15 or 0.35
	end
end

local function tellFighters(foe, hp)
	for p in pairs(foe.fighters) do
		if p.Parent then
			p:SetAttribute("FoeHP", hp)
		end
	end
end

local function endFight(foe, won)
	for p in pairs(foe.fighters) do
		if p.Parent then
			p:SetAttribute("FoeName", nil)
			p:SetAttribute("FoeTitle", nil)
			p:SetAttribute("FoeHP", nil)
		end
	end
	foe.fighters = {}
	setMist(foe, false)
	if not won and foe.e and not foe.e.dead then
		-- nobody left to fight: it goes back to the middle, whole again
		local e = foe.e
		Enemies.removeAdds(e)
		Enemies.all[e.model] = nil
		e.dead = true
		e.reset = true
		e.model:Destroy()
		foe.e = nil
	end
end

local function begin(foe)
	if Enemies.ensureGround then
		Enemies.ensureGround(foe.center)
	end
	local def = foe.def
	-- every fight starts fresh: the first phase's speed and moves
	def.speed = 15
	def.abilities = { "marks", "sweep", "line", "nova" }
	if #def.adds > 0 then
		table.insert(def.abilities, "summon")
	end
	local e = Enemies.spawn(def.id, foe.center, foe.center, def, def.level)
	e.foe = foe
	if e.gui then
		e.gui.Enabled = false -- the bar at the bottom of the screen shows its health instead
	end
	foe.e = e
	setMist(foe, true)
	local first = next(foe.fighters)
	if first then
		Enemies.provoke(e, first)
	end
	e.hum.HealthChanged:Connect(function(h)
		local frac = math.max(0, h / e.hum.MaxHealth)
		tellFighters(foe, frac)
		if frac < 0.5 and not e.phase2 and not e.dead then
			-- the second phase: it glows with rage, moves faster and fights harder
			e.phase2 = true
			e.damage = e.damage * 1.3
			def.speed = 20
			def.abilities = { "marks", "marks", "line", "sweep", "nova" }
			if #def.adds > 0 then
				table.insert(def.abilities, "summon")
			end
			e.special = 0.6
			e.model:SetAttribute("Phase", 2)
			local hl = Instance.new("Highlight")
			hl.FillColor = def.color
			hl.FillTransparency = 0.7
			hl.OutlineColor = def.color
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = e.model
			for p in pairs(foe.fighters) do
				Net.get("Act"):FireClient(p, "phase", def.name)
			end
		end
	end)
end

-- Main calls this when a foe falls (through Enemies.onGuardianDefeated)
function Ruins.felled(def)
	local foe
	for _, f in ipairs(Ruins.foes) do
		if f.def == def then
			foe = f
		end
	end
	if not foe then
		return
	end
	local fighters = foe.fighters
	for p in pairs(fighters) do
		if p.Parent then
			local mask = p:GetAttribute("Foes") or 0
			local first = math.floor(mask / 2 ^ (def.foe - 1)) % 2 == 0
			if first then
				p:SetAttribute("Foes", mask + 2 ^ (def.foe - 1))
			end
			Net.get("Act"):FireClient(p, "felled", def.name)
			-- everyone in the fight gets it for their jobs, not only whoever struck last
			if foe.e and p ~= foe.e.lastHit then
				require(script.Parent.Quests).onKill(p, def.id)
			end
			if Ruins.onFoeFelled then
				Ruins.onFoeFelled(p, def, first)
			end
		end
	end
	foe.e = nil
	endFight(foe, true)
	foe.downUntil = os.clock() + 240
end

function Ruins.start()
	task.spawn(function()
		while true do
			task.wait(0.4)
			for _, foe in ipairs(Ruins.foes) do
				local inside = {}
				local any = false
				for _, p in ipairs(Players:GetPlayers()) do
					local root = Util.alive(p)
					if root then
						local d = (root.Position - foe.center) * Vector3.new(1, 0, 1)
						if d.Magnitude < foe.radius - 3 and math.abs(root.Position.Y - foe.center.Y) < 60 then
							inside[p] = true
							any = true
						end
					end
				end
				if foe.e and foe.e.dead and next(foe.fighters) ~= nil then
					endFight(foe, false)
					foe.e = nil
				end
				if foe.e and not foe.e.dead then
					-- in a fight: anyone inside joins it; when nobody is left, it ends
					for p in pairs(inside) do
						if not foe.fighters[p] then
							foe.fighters[p] = true
							p:SetAttribute("FoeName", foe.def.name)
							p:SetAttribute("FoeTitle", foe.def.title)
							p:SetAttribute("FoeHP", foe.e.hum.Health / foe.e.hum.MaxHealth)
						end
					end
					for p in pairs(foe.fighters) do
						if not inside[p] then
							foe.fighters[p] = nil
							if p.Parent then
								p:SetAttribute("FoeName", nil)
								p:SetAttribute("FoeTitle", nil)
								p:SetAttribute("FoeHP", nil)
							end
						end
					end
					if next(foe.fighters) == nil then
						endFight(foe, false)
					end
				elseif any and os.clock() > (foe.downUntil or 0) then
					for p in pairs(inside) do
						foe.fighters[p] = true
						p:SetAttribute("FoeName", foe.def.name)
						p:SetAttribute("FoeTitle", foe.def.title)
						p:SetAttribute("FoeHP", 1)
						Net.get("Act"):FireClient(p, "foe", foe.def.name, foe.def.title)
					end
					local ok, err = pcall(begin, foe)
					if not ok then
						warn("[Wizard Meadow] great foe failed to wake: " .. tostring(err))
						endFight(foe, false)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, foe in ipairs(Ruins.foes) do
			foe.fighters[p] = nil
		end
	end)
end

return Ruins
