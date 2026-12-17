-- The shape of the land, exactly as the browser game works it out (its rawH and groundH):
-- the flat meadow in the middle, four biomes round it, four in the corners and four wild lands
-- in the outer ring, each with its own hills; then villages, camps and the lake flattened in.
-- Takes and returns studs (the browser game works in metres; 1 m = 3 studs).
local W = require(script.Parent:WaitForChild("WorldData"))

local Atlas = require(script.Parent:WaitForChild("Atlas"))
local Ground = {}
local K = W.consts
local sin, cos, abs, sqrt, floor, max = math.sin, math.cos, math.abs, math.sqrt, math.floor, math.max
local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end

local VOLC = { x = W.places.volc.pos.X / 3, z = W.places.volc.pos.Z / 3, r = W.places.volc.r / 3 }
local LAKE = { x = W.places.lake.pos.X / 3, z = W.places.lake.pos.Z / 3, r = W.places.lake.r / 3 }
-- A height query only needs the flattened sites that overlap its cell.
-- Keep the original order where pads overlap.
local PADS, NONE = {}, {}
local function cell(x, z)
	return floor(x / 64) * 4096 + floor(z / 64)
end
local rules = require(script.Parent:WaitForChild("StarRules"))
local pads = {}
for i, v in ipairs(W.pads) do pads[i] = v end
pads[#pads + 1] = { rules.Center.X, rules.Center.Z, rules.Radius + 3, rules.Center.Y - 1.2 }
for _, v in ipairs(pads) do
	local p = { v[1] / 3, v[2] / 3, v[3] / 3, v[4] / 3 }
	local r = p[3] * 1.7
	for i = floor((p[1] - r) / 64), floor((p[1] + r) / 64) do
		for j = floor((p[2] - r) / 64), floor((p[2] + r) / 64) do
			local id = i * 4096 + j
			PADS[id] = PADS[id] or {}
			table.insert(PADS[id], p)
		end
	end
end
local A = {}
for i, b in ipairs(W.biomes) do
	A[i] = b.a
end

local H = {
	function(x, z) -- snow
		return (sin(x * 0.013 + 0.4) * cos(z * 0.011) + 1) * 13 + abs(sin(x * 0.031 + z * 0.017)) * 7 + sin(x * 0.07) * cos(z * 0.08) * 1.2
	end,
	function(x, z) -- lava
		return sin(x * 0.04) * cos(z * 0.035) * 4.5 + abs(sin(x * 0.09 + z * 0.07)) * 2.2 + 2
	end,
	function(x, z) -- desert
		return sin(x * 0.05 + sin(z * 0.02) * 2) * 2.4 + sin(z * 0.012 + 0.7) * 3.5 + sin(x * 0.013) * 2 + 1.5
	end,
	function(x, z) -- swamp
		return -1.25 + sin(x * 0.07 + 1) * cos(z * 0.06) * 1.0 + sin(x * 0.021 + z * 0.017) * 0.7
	end,
	function(x, z) -- crystal
		return (sin(x * 0.011 + 1.1) * cos(z * 0.013) + 1) * 15 + abs(sin(x * 0.027 - z * 0.021)) * 11 + abs(sin(x * 0.09 + z * 0.05)) * 1.5
	end,
	function(x, z) -- canyon
		local b = sin(x * 0.018 + 1) * cos(z * 0.015) * 14 + sin(x * 0.05) * 2.2 + 8
		local f = b / 5 - floor(b / 5)
		return floor(b / 5) * 5 + smooth(0.72, 1, f) * 5
	end,
	function(x, z) -- jungle
		return sin(x * 0.03) * cos(z * 0.028) * 5 + sin(x * 0.011 + z * 0.009) * 6 + 3
	end,
	function(x, z) -- haunted
		return sin(x * 0.06) * cos(z * 0.05) * 1.2 + sin(x * 0.013) * 2 + 1
	end,
	function(x, z) -- sky
		return (sin(x * 0.012 + 0.7) * cos(z * 0.014) + 1) * 9 + abs(sin(x * 0.035 + z * 0.02)) * 6 + sin(x * 0.08) * cos(z * 0.07) * 1.2 + 14
	end,
	function(x, z) -- caldera
		local d = sqrt((x - VOLC.x) ^ 2 + (z - VOLC.z) ^ 2)
		local u = max(0, 1 - d / VOLC.r)
		return sin(x * 0.03) * cos(z * 0.033) * 3 + abs(sin(x * 0.07 + z * 0.05)) * 2 + 3 + (u > 0 and 96 * u ^ 1.7 or 0) - 42 * (1 - smooth(22, 56, d))
	end,
	function(x, z) -- coast
		local r = sqrt(x * x + z * z)
		return 2.4 + sin(x * 0.02) * cos(z * 0.025) * 1.2 + sin(x * 0.07 + z * 0.05) * 0.5 - smooth(1380, 1540, r) * 5.2 + max(0, sin(x * 0.021 + 1) * sin(z * 0.019 + 2) - 0.55) * 14 * smooth(1440, 1520, r)
	end,
	function(x, z) -- fungal
		return sin(x * 0.025) * cos(z * 0.03) * 4 + abs(sin(x * 0.06 - z * 0.045)) * 3 + sin(x * 0.09 + 1) * cos(z * 0.08) * 1.0 + 4.5
	end,
}

-- how much of each biome is at (x, z), in metres; fills w[1..12] and returns the total
local function biomeW(x, z, w)
	local r = sqrt(x * x + z * z)
	local o, o2, o3 = smooth(K.RING0, K.RING1, r), smooth(K.OUT0, K.OUT1, r), smooth(K.OUT2, K.OUT3, r)
	local k = 1 - o3
	local th = math.atan2(z, x)
	for i = 1, 8 do
		local d = th - A[i]
		local c, c2 = cos(d), cos(2 * d)
		local e = (c > 0 and c2 > 0) and c2 * c2 or 0
		if i <= 4 then
			w[i] = o * ((1 - o2) * (c > 0 and c * c or 0) + o2 * e) * k
		else
			w[i] = o * o2 * e * k
		end
	end
	for i = 9, 12 do
		local c = cos(th - A[i])
		w[i] = c > 0 and o * o3 * c * c or 0
	end
	return o
end

local bw = table.create(12, 0)
local function rawH(x, z)
	local r = sqrt(x * x + z * z)
	local m = 0
	if r >= K.FLAT0 then
		local a, b = smooth(K.FLAT0, K.FLAT1, r), smooth(140, 240, r)
		m = (sin(x * 0.043 + 0.5) * cos(z * 0.037) * 1.7 + sin(x * 0.011 + z * 0.093 + 1.7) * 1.0) * a + sin(x * 0.017 + 1.3) * cos(z * 0.021 + 0.4) * 4.5 * b
	end
	local o = biomeW(x, z, bw)
	local h = m * (1 - o)
	if o > 0 then
		for i = 1, 12 do
			if bw[i] > 0 then
				h = h + bw[i] * H[i](x, z)
			end
		end
	end
	local f = smooth(1690, 1840, r)
	return h + f * f * 80
end

local function groundH(x, z)
	local h = rawH(x, z)
	for _, p in ipairs(PADS[cell(x, z)] or NONE) do
		local dx, dz = x - p[1], z - p[2]
		if abs(dx) < p[3] * 1.7 and abs(dz) < p[3] * 1.7 then
			local d = sqrt(dx * dx + dz * dz)
			if d < p[3] * 1.7 then
				h = lerp(h, p[4], 1 - smooth(p[3], p[3] * 1.7, d))
			end
		end
	end
	local dl = sqrt((x - LAKE.x) ^ 2 + (z - LAKE.z) ^ 2)
	if dl < LAKE.r * 1.12 then
		h = h - 2.3 * (1 - smooth(LAKE.r * 0.45, LAKE.r * 1.12, dl))
	end
	return h
end

-- ── the realms ──
-- The meadow is the hub; each biome has been torn off into a realm of its own far away (see
-- WorldData.realms): a point in a realm is the browser game's point plus that realm's offset.
local REALMS = W.realms
Ground.realms = REALMS
-- which realm (1 = the meadow, 2-13 the biomes in order) a point in the Roblox world is in, if any
function Ground.realmAt(x, z)
	for i, r in ipairs(REALMS) do
		local o, b = r.offset, r.bbox
		if x >= b[1] + o.X and x <= b[2] + o.X and z >= b[3] + o.Z and z <= b[4] + o.Z then
			return i, r
		end
	end
	return nil
end
-- the browser game's own point (in studs) for a point in the Roblox world
function Ground.toOriginal(x, z)
	local i, r = Ground.realmAt(x, z)
	if r then
		return x - r.offset.X, z - r.offset.Z, i, r.offset
	end
	return x, z, nil, Vector3.zero
end
-- which realm a point of the browser game's world (in metres) belongs to, and by how much it wins
local aw = table.create(12, 0)
function Ground.assign(xm, zm)
	local o = biomeW(xm, zm, aw)
	-- each realm is a few biomes joined: it is as strong as its strongest one
	local best, second, bi = 1 - o, -1, 1
	for ri = 2, #REALMS do
		local v = 0
		for _, m in ipairs(REALMS[ri].members) do
			if aw[m] > v then
				v = aw[m]
			end
		end
		if v > best then
			second, best, bi = best, v, ri
		elseif v > second then
			second = v
		end
	end
	return bi, best - second
end

-- Outer land uses continuous relief across region boundaries. A separate height
-- field leaves the old island coordinates available to all six dimensions.
local function hinterland(x,z,r)
	local broad=math.noise(x/665,z/665,2.75)
	local detail=math.noise(x/165,z/165,7.1)
	local relief, weight = 0, 0
	for _,b in ipairs(Atlas.zones) do
		local w=1/(0.2+((x-b.center.X)^2+(z-b.center.Z)^2)/1000000)
		w=w*w*w
		relief,weight=relief+w*b[7],weight+w
	end
	local strength=relief/weight
	local h=11+strength*(0.36+broad+detail*0.22)+2.5*math.noise(x/64,z/64)
	-- Low pools below the fen, mesas and wind-carved sand ridges.
	local function influence(i)
		local p=Atlas.zones[i].center
		return 1-smooth(520,1550,sqrt((x-p.X)^2+(z-p.Z)^2))
	end
	h=h-influence(5)*18+influence(10)*sin(z/35+sin(x/88)*2)*5
	local terrace=h/10
	h=lerp(h,10*(floor(terrace)+smooth(0.25,0.85,terrace-floor(terrace))),influence(9)*0.75)
	local river=abs(r-3080-165*sin(x/460)-125*cos(z/370))
	h=lerp(h,-6+detail*3,1-smooth(13,165,river))
	if h<4 then h=lerp(4,h,smooth(10,44,Atlas.roadDistance(x,z))) end
	return lerp(h,-12,smooth(5530,Atlas.edge(x,z),r))
end

local function rawSurface(x,z,ri)
	if ri==1 then
		local r2=x*x+z*z
		if r2>820^2 then
			local r=sqrt(r2)
			local h=hinterland(x,z,r)
			if r>=1110 then return h end
			return lerp(groundH(x/3,z/3)*3,h,smooth(820,1110,r))
		end
	end
	return groundH(x/3,z/3)*3
end
for _,s in ipairs(Atlas.sites) do
	local o=REALMS[s.realm].offset
	s.height=max(4,rawSurface(s.pos.X-o.X,s.pos.Z-o.Z,s.realm))
end
function Ground.hOriginal(x,z,ri)
	local h=rawSurface(x,z,ri)
	if ri then
		local o=REALMS[ri].offset
		local s,d=Atlas.near(x+o.X,z+o.Z,52)
		if s then return lerp(s.height,h,smooth(s.radius,s.radius+52,d)) end
	end
	return h
end

function Ground.h(x,z)
	local ox,oz,i,off=Ground.toOriginal(x,z)
	return Ground.hOriginal(ox,oz,i)+off.Y
end
function Ground.inside(ri,x,z)
	if ri==1 then
		local margin=(Atlas.edge(x,z)-sqrt(x*x+z*z))/160
		return margin>0, math.clamp(margin+0.06,0,1)
	end
	local owner,margin=Ground.assign(x/3,z/3)
	return owner==ri and margin>=0.06 and x*x+z*z<(K.PLAY_R*3)^2,margin
end

-- the same point on the ground
function Ground.at(v)
	return Vector3.new(v.X, Ground.h(v.X, v.Z), v.Z)
end

-- which biome (1-12) is strongest at (x, z), and how strong; 0 in the meadow
local wb = table.create(12, 0)
function Ground.biomeOriginal(x, z)
	local o = biomeW(x / 3, z / 3, wb)
	local best, bi = 0, 0
	for i = 1, 12 do
		if wb[i] > best then
			best, bi = wb[i], i
		end
	end
	return bi, best, o
end
-- the same for a point of the Roblox world
function Ground.biome(x, z)
	local ox, oz = Ground.toOriginal(x, z)
	return Ground.biomeOriginal(ox, oz)
end

-- water levels, in studs
Ground.WATER_Y = K.WATER_Y * 3
Ground.SWAMP_Y = K.SWAMP_Y * 3
Ground.SEA_Y = K.SEA_Y * 3
Ground.LAKE = Vector3.new(LAKE.x * 3, Ground.WATER_Y, LAKE.z * 3)
Ground.RADIUS = K.PLAY_R * 3

return Ground
