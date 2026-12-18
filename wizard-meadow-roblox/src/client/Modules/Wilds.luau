-- The wild trees, rocks and growth of the mainland outside the meadow, built on this computer only
-- around the player. Every region grows its own kind: pines, round broadleaf trees, flat acacias,
-- weeping willows, palms, giant mushrooms, crystal clusters and stacked mesa rock. Fixed seeds
-- give every player the same forest.
-- Each thing is set on the terrain that was actually built (a downward ray), never in water,
-- on a road or a site, or on a cliff. A tile whose ground isn't built yet waits and tries again.
-- Trunks and rocks are solid. Leaves are not, so they never trap the camera or a wizard.
-- Tiles are built a few parts per frame (nearest first) and kept a little past the view radius,
-- so walking back and forth doesn't rebuild them.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RunService = game:GetService("RunService")
local A, G = require(Shared.Atlas), require(Shared.Ground)
local Perf = require(script.Parent.Perf)
local player = game:GetService("Players").LocalPlayer
local C, V, M = Color3.fromRGB, Vector3.new, Enum.Material
local CF, rot = CFrame.new, CFrame.Angles
local TAU = math.pi * 2

local Wilds = {}
local SIZE = 112 -- studs per tile side
local BUDGET = 0.0025 -- seconds of building per frame

local bark, barkDark, palmBark = C(105, 76, 54), C(78, 58, 44), C(150, 120, 84)
local stoneC, cream = C(128, 124, 122), C(250, 240, 214)

local root = Instance.new("Folder")
root.Name = "Wilds"
root.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
rayParams.IgnoreWater = false

-- how thick each region's wild growth is: trees per tile at most, and the share that are trees
local SWAY = { pine = 0.8, palm = 1.7, oak = 1, acacia = 0.7, willow = 1.3, cap = 0.25, spire = 0, mesa = 0 }
local DENSITY = {
	[1] = { 22, 0.85 }, -- Silverpine: deep pine wood
	[2] = { 12, 0.55 }, -- Sunpetal Downs: open meadow, scattered oaks
	[3] = { 16, 0.7 }, -- Rosewood Vale
	[4] = { 9, 0.5 }, -- Amber Prairie: lone acacias in the grass
	[5] = { 12, 0.7 }, -- Mistwillow Fen
	[6] = { 16, 0.75 }, -- Twilight Grove
	[7] = { 12, 0.7 }, -- Winterglass Range: hardy pines
	[8] = { 8, 0.6 }, -- Opal Badlands: crystal clusters
	[9] = { 7, 0.6 }, -- Copper Mesa: rock stacks
	[10] = { 6, 0.55 }, -- Pearl Dunes: palms
	[11] = { 24, 0.85 }, -- Rainstone Canopy: thick jungle
	[12] = { 14, 0.75 }, -- Mooncap Basin
}

-- ── the shapes ──
-- a part list is built first (cheap, no instances); the parts are made a few at a time later
local function piece(list, shape, size, cframe, color, mat, solid)
	table.insert(list, { shape, size, cframe, color, mat or M.SmoothPlastic, solid })
end
local function ball(list, at, d, color, mat)
	piece(list, Enum.PartType.Ball, V(d, d, d), at, color, mat or M.SmoothPlastic, false)
end
-- a cylinder standing up, from its foot
local function post(list, base, h, d, color, mat, solid, lean)
	local up = base * (lean or CF()) * CF(0, h / 2, 0)
	piece(list, Enum.PartType.Cylinder, V(h, d, d), up * rot(0, 0, math.pi / 2), color, mat or M.Wood, solid)
	return base * (lean or CF()) * CF(0, h, 0)
end
-- a flat disc lying down, centred on `at`
local function disc(list, at, w, h, color, mat)
	piece(list, Enum.PartType.Cylinder, V(h, w, w), at * rot(0, 0, math.pi / 2), color, mat or M.SmoothPlastic, false)
end
-- a pointed tip: a cube standing on one corner
local function tip(list, at, w, color, mat, solid)
	piece(list, Enum.PartType.Block, V(w, w, w), at * CF(0, w * 0.35, 0) * rot(0.6155, 0, math.pi / 4), color, mat or M.SmoothPlastic, solid)
end

local function shade(base, rng, spread)
	local h, s, v = base:ToHSV()
	return Color3.fromHSV((h + rng:NextNumber(-0.02, 0.02)) % 1, math.clamp(s * rng:NextNumber(0.85, 1.1), 0, 1), math.clamp(v * rng:NextNumber(1 - spread, 1 + spread * 0.6), 0, 1))
end

local function pine(list, base, rng, leaf, s, snowy)
	local h = 26 * s
	post(list, base, h * 0.6, 1.6 * s, barkDark, M.Wood, true)
	-- tiers of needles, each a skirt of three discs narrowing upwards
	local tiers = 4
	for t = 0, tiers - 1 do
		local f = 1 - t / tiers
		local w = (6 + 11 * f) * s
		local y = h * 0.24 + t * h * 0.18
		local col = shade(leaf:Lerp(C(20, 40, 30), 0.18 * (1 - f)), rng, 0.06)
		local at = base * CF(rng:NextNumber(-0.3, 0.3), y, rng:NextNumber(-0.3, 0.3))
		disc(list, at, w, 1.6 * s, col)
		disc(list, at * CF(0, 1.5 * s, 0), w * 0.72, 1.6 * s, col:Lerp(leaf, 0.3))
		disc(list, at * CF(0, 3 * s, 0), w * 0.42, 1.6 * s, snowy and cream or col:Lerp(cream, 0.08))
	end
	tip(list, base * CF(0, h * 0.24 + tiers * h * 0.18, 0), 2.6 * s, snowy and cream or leaf)
end

local function broadleaf(list, base, rng, leaf, s, kind)
	local lean = rot(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
	if kind == "acacia" then
		-- a forked trunk and a wide flat crown
		local top = post(list, base, 11 * s, 1.5 * s, bark, M.Wood, true, lean)
		for k = 0, 2 do
			local a = k * TAU / 3 + rng:NextNumber(0, 1)
			piece(list, Enum.PartType.Block, V(0.9, 6, 0.9) * s, top * rot(0, a, 0) * rot(0.6, 0, 0) * CF(0, 2.6 * s, 0), bark, M.Wood, false)
		end
		local crown = top * CF(0, 4.2 * s, 0)
		disc(list, crown, 22 * s, 2.4 * s, leaf)
		disc(list, crown * CF(1.5 * s, 1.6 * s, -1 * s), 15 * s, 1.8 * s, shade(leaf, rng, 0.12))
		return
	end
	local h = (kind == "willow" and 10 or 12) * s
	local top = post(list, base, h, 2 * s, bark, M.Wood, true, lean)
	local r = (kind == "willow" and 8 or 7) * s
	-- a crown of overlapping balls, light on top, darker underneath
	ball(list, top * CF(0, r * 0.35, 0), r * 2, leaf)
	for k = 1, 4 do
		local a = k * TAU / 4 + rng:NextNumber(-0.4, 0.4)
		local d = r * rng:NextNumber(0.55, 0.8)
		ball(list, top * CF(math.cos(a) * d, rng:NextNumber(-0.25, 0.45) * r, math.sin(a) * d), r * rng:NextNumber(1.1, 1.45), shade(leaf, rng, 0.14))
	end
	ball(list, top * CF(rng:NextNumber(-1, 1) * s, r * 0.95, rng:NextNumber(-1, 1) * s), r * 1.2, leaf:Lerp(cream, 0.12))
	if kind == "willow" then
		-- hanging curtains of leaves
		for k = 0, 7 do
			local a = k * TAU / 8 + rng:NextNumber(-0.2, 0.2)
			local len = rng:NextNumber(7, 11) * s
			piece(list, Enum.PartType.Block, V(1.4 * s, len, 0.5 * s), top * rot(0, a, 0) * CF(0, -len / 2 + 1.5 * s, r * 1.05) * rot(0.12, 0, 0), shade(leaf, rng, 0.1), M.SmoothPlastic, false)
		end
	end
end

local function palm(list, base, rng, leaf, s, tall)
	local h = (tall and 26 or 18) * s
	local bend = rng:NextNumber(0.1, 0.28)
	local cf = base * rot(0, rng:NextNumber(0, TAU), 0)
	local seg = 3
	for k = 1, seg do
		cf = post(list, cf, h / seg, (1.9 - k * 0.2) * s, k % 2 == 0 and palmBark or palmBark:Lerp(barkDark, 0.25), M.Wood, k == 1, rot(bend / seg * k, 0, 0))
	end
	ball(list, cf * CF(0, 0.4 * s, 0), 2.6 * s, palmBark:Lerp(C(90, 70, 40), 0.5))
	-- drooping fronds: thin wedges, thick at the crown and thinning to the tip
	for k = 0, 5 do
		local a = k * TAU / 6 + rng:NextNumber(-0.2, 0.2)
		local len = rng:NextNumber(10, 13) * s
		piece(list, "wedge", V(2.6 * s, 1.4 * s, len), cf * rot(0, a, 0) * rot(0.3, 0, 0) * CF(0, 0, len * 0.5) * rot(0, math.pi, 0), shade(leaf, rng, 0.12), M.SmoothPlastic, false)
	end
end

local function mushroom(list, base, rng, leaf, s, glow)
	local h = rng:NextNumber(9, 16) * s
	local top = post(list, base, h, 2.6 * s, cream:Lerp(leaf, 0.15), M.SmoothPlastic, true, rot(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.12, 0.12)))
	local w = rng:NextNumber(12, 17) * s
	-- a domed cap: a wide disc with a smaller dome over it, and pale spots
	disc(list, top, w, 2.2 * s, leaf)
	disc(list, top * CF(0, 1.8 * s, 0), w * 0.72, 2 * s, shade(leaf, rng, 0.1))
	disc(list, top * CF(0, 3.2 * s, 0), w * 0.4, 1.4 * s, shade(leaf, rng, 0.1))
	for k = 1, 3 do
		local a = rng:NextNumber(0, TAU)
		ball(list, top * CF(math.cos(a) * w * 0.3, 2.9 * s, math.sin(a) * w * 0.3), 1.6 * s, glow and leaf:Lerp(cream, 0.6) or cream, glow and M.Neon or M.SmoothPlastic)
	end
end

local function crystals(list, base, rng, leaf, s, deep)
	for k = 1, rng:NextInteger(3, 5) do
		local a = rng:NextNumber(0, TAU)
		local d = k == 1 and 0 or rng:NextNumber(2, 4.5) * s
		local h = (k == 1 and 16 or rng:NextNumber(6, 12)) * s
		local w = (k == 1 and 3.6 or rng:NextNumber(1.8, 2.8)) * s
		local tilt = k == 1 and CF() or rot(rng:NextNumber(0.2, 0.5), 0, 0)
		local at = base * rot(0, a, 0) * CF(0, -1, d) * tilt
		piece(list, Enum.PartType.Block, V(w, h, w), at * CF(0, h / 2, 0) * rot(0, math.pi / 4, 0), k == 1 and leaf or deep, M.Glass, true)
		tip(list, at * CF(0, h - w * 0.2, 0), w * 0.82, k == 1 and leaf or deep, M.Glass, true)
	end
end

local function mesa(list, base, rng, leaf, s, band)
	local y = -2
	local w = rng:NextNumber(12, 18) * s
	for k = 0, rng:NextInteger(2, 4) do
		local h = rng:NextNumber(3.5, 6) * s
		piece(list, Enum.PartType.Block, V(w, h, w * rng:NextNumber(0.75, 1)), base * CF(rng:NextNumber(-1, 1), y + h / 2, rng:NextNumber(-1, 1)) * rot(0, rng:NextNumber(-0.2, 0.2), 0), k % 2 == 0 and band or leaf, M.Sandstone, true)
		y = y + h
		w = w * rng:NextNumber(0.68, 0.85)
	end
end

local function boulder(list, base, rng, tint, s)
	local w = rng:NextNumber(4, 8) * s
	piece(list, Enum.PartType.Block, V(w, w * 0.7, w * 0.85), base * CF(0, w * 0.2, 0) * rot(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, TAU), rng:NextNumber(-0.3, 0.3)), stoneC:Lerp(tint, 0.2), M.Slate, true)
	if rng:NextNumber() < 0.6 then
		local v = w * 0.55
		piece(list, Enum.PartType.Block, V(v, v * 0.8, v), base * CF(w * 0.55, v * 0.2, w * 0.2) * rot(0.3, rng:NextNumber(0, TAU), 0.2), stoneC:Lerp(tint, 0.3), M.Slate, true)
	end
end

local function bush(list, base, rng, leaf, s)
	local r = rng:NextNumber(3, 5) * s
	ball(list, base * CF(0, r * 0.25, 0), r * 1.6, shade(leaf, rng, 0.15))
	ball(list, base * CF(r * 0.6, r * 0.1, r * 0.2), r * 1.1, shade(leaf, rng, 0.15))
end

-- what grows at one spot of one region
local function plan(list, region, base, rng)
	local zone = A.zones[region]
	local kind, leaf = zone[6], zone[5]
	local d = DENSITY[region]
	local s = rng:NextNumber(0.75, 1.3)
	local roll = rng:NextNumber()
	if roll > d[2] then
		if roll > d[2] + (1 - d[2]) * 0.5 then
			boulder(list, base, rng, zone[4], rng:NextNumber(0.7, 1.4))
		elseif kind ~= "spire" and kind ~= "mesa" then
			bush(list, base, rng, leaf:Lerp(C(70, 120, 60), 0.4), s)
		else
			boulder(list, base, rng, zone[4], 0.6)
		end
		return
	end
	if kind == "pine" then
		pine(list, base, rng, shade(leaf:Lerp(C(30, 80, 60), 0.35), rng, 0.15), s, region == 7)
	elseif kind == "palm" and (region ~= 11 or rng:NextNumber() < 0.45) then
		palm(list, base, rng, leaf, s, region == 11)
	elseif kind == "cap" then
		mushroom(list, base, rng, shade(leaf, rng, 0.15), s, region == 12)
	elseif kind == "spire" then
		crystals(list, base, rng, leaf, s, zone[4])
	elseif kind == "mesa" then
		mesa(list, base, rng, zone[4], s, leaf)
	else
		-- the jungle's palms grow among broad trees; the oaks of the vale bloom pink
		broadleaf(list, base, rng, shade(leaf, rng, 0.12), s, kind)
	end
end

-- ── tiles ──
local tiles = {}

-- the spots one tile grows things on, with what each is (no instances yet)
local function spots(t)
	local rng = Random.new((t.i + 90) * 1024 + t.j + 90)
	-- woods and clearings: thickness rises and falls across the land
	local wood = math.clamp(0.55 + math.noise(t.i / 5, t.j / 5, 3.63) * 0.9, 0.15, 1)
	t.todo = {}
	for _ = 1, 26 do
		local x, z = (t.i + rng:NextNumber()) * SIZE, (t.j + rng:NextNumber()) * SIZE
		local keep = rng:NextNumber()
		local region = A.zone(x, z)
		local d = DENSITY[region]
		if d and keep < wood * d[1] / 26 * (Perf.low and 0.6 or 1) then
			table.insert(t.todo, { x = x, z = z, region = region, seed = rng:NextInteger(1, 2 ^ 30) })
		end
	end
end

-- settle one spot on the ground; false if the ground there isn't built yet
local function settle(t, s)
	if not G.inside(1, s.x, s.z) or A.near(s.x, s.z, 14) or A.roadDistance(s.x, s.z) < 14 then
		return true
	end
	local guess = G.h(s.x, s.z)
	local hit = workspace:Raycast(V(s.x, guess + 120, s.z), V(0, -260, 0), rayParams)
	if not hit then
		return false
	end
	if hit.Material == Enum.Material.Water or hit.Normal.Y < 0.82 then
		return true
	end
	local rng = Random.new(s.seed)
	-- sink the foot a little so nothing floats on a slope
	local base = CF(hit.Position - V(0, 0.6 + (1 - hit.Normal.Y) * 8, 0)) * rot(0, rng:NextNumber(0, TAU), 0)
	local first = #t.parts + 1
	plan(t.parts, s.region, base, rng)
	-- how much it bends in the wind: palms most, mushrooms barely, rock not at all
	local kind = A.zones[s.region][6]
	local bend = SWAY[kind] or 1
	if bend > 0 and #t.parts >= first then
		table.insert(t.trees, { base = base, inv = base:Inverse(), from = first, to = #t.parts, bend = bend, phase = (s.x * 0.13 + s.z * 0.07) % TAU })
	end
	return true
end

-- ── the wind ──
-- Leaves and fronds (never the solid trunks) lean from the tree's foot, in gusts, near the camera.
local swayParts, swayCFs = {}, {}
local function sway(now, cam)
	local reach = 150
	local gust = 0.55 + 0.45 * math.sin(now * 0.31) * math.sin(now * 0.19 + 2)
	local n = 0
	for _, t in pairs(tiles) do
		for _, tree in ipairs(t.trees) do
			local d = tree.base.Position - cam
			if d.X * d.X + d.Z * d.Z < reach * reach then
				local ph = tree.phase
				local ax = (math.sin(now * 1.1 + ph) * 0.016 + math.sin(now * 2.9 + ph * 1.7) * 0.005) * tree.bend * gust
				local az = (math.cos(now * 0.9 + ph) * 0.012 + math.sin(now * 3.3 + ph) * 0.004) * tree.bend * gust
				local lean = tree.base * CFrame.Angles(ax, 0, az)
				for k = tree.from, tree.to do
					local p = t.parts[k]
					local part = p[7]
					if part and not p[6] then
						p[8] = p[8] or tree.inv * p[3]
						n = n + 1
						swayParts[n], swayCFs[n] = part, lean * p[8]
					end
				end
			end
		end
	end
	for i = n + 1, #swayParts do
		swayParts[i], swayCFs[i] = nil, nil
	end
	if n > 0 then
		workspace:BulkMoveTo(swayParts, swayCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function make(t, p)
	local part
	if p[1] == "wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
		part.Shape = p[1]
	end
	part.Anchored = true
	part.Size = p[2]
	part.CFrame = p[3]
	part.Color = p[4]
	part.Material = p[5]
	part.CanCollide = p[6] and true or false
	part.CanTouch = false
	if not p[6] then
		part.CanQuery = false
	end
	part.CastShadow = not Perf.low
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = t.folder
	p[7] = part
end

-- spend this frame's budget on the nearest unfinished tiles
local function work(cx, cz)
	local t0 = os.clock()
	local order = {}
	for _, t in pairs(tiles) do
		if not t.done then
			table.insert(order, t)
		end
	end
	table.sort(order, function(a, b)
		return (a.i - cx) ^ 2 + (a.j - cz) ^ 2 < (b.i - cx) ^ 2 + (b.j - cz) ^ 2
	end)
	for _, t in ipairs(order) do
		if os.clock() > t.wait then
			if not t.todo then
				spots(t)
			end
			while t.k <= #t.todo do
				if not settle(t, t.todo[t.k]) then
					-- its ground is still being built: come back in a moment
					t.wait = os.clock() + 1.5
					break
				end
				t.k = t.k + 1
				if os.clock() - t0 > BUDGET then
					return
				end
			end
			while t.n <= #t.parts do
				make(t, t.parts[t.n])
				t.n = t.n + 1
				if t.n % 8 == 0 and os.clock() - t0 > BUDGET then
					return
				end
			end
			if t.k > #t.todo then
				t.done = true
			end
		end
		if os.clock() - t0 > BUDGET then
			return
		end
	end
end

function Wilds.start()
	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer = timer + dt
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local p = hrp and hrp.Position
		local active = p and G.realmAt(p.X, p.Z) == 1 and p.X * p.X + p.Z * p.Z > 600 ^ 2
		local cx, cz = p and math.floor(p.X / SIZE) or 0, p and math.floor(p.Z / SIZE) or 0
		if timer > 0.25 then
			timer = 0
			local radius = Perf.low and 2 or 3
			-- drop tiles well behind, start new ones in view
			for key, t in pairs(tiles) do
				if not active or math.max(math.abs(cx - t.i), math.abs(cz - t.j)) > radius + 1 then
					t.folder:Destroy()
					tiles[key] = nil
				end
			end
			if active then
				for i = cx - radius, cx + radius do
					for j = cz - radius, cz + radius do
						local key = i * 4096 + j
						if not tiles[key] then
							local f = Instance.new("Folder")
							f.Name = i .. "," .. j
							f.Parent = root
							tiles[key] = { i = i, j = j, folder = f, parts = {}, trees = {}, k = 1, n = 1, wait = 0, done = false }
						end
					end
				end
			end
		end
		if active then
			work(cx, cz)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not Perf.low and next(tiles) then
			sway(os.clock(), workspace.CurrentCamera.CFrame.Position)
		end
	end)
end

return Wilds
