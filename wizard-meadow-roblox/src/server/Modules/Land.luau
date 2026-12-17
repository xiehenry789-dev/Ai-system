-- The land itself, from the browser game's own height formula (Shared/Ground), torn into realms:
-- the meadow is a floating island in the middle of everything, and pairs of neighbouring biomes
-- make six realms far away, reached through scattered mainland portals. Most float in
-- their own sky with ragged rock beneath them; Skyreach drifts high above the clouds; the Mire
-- Below (the swamp and the Gloamwood) lies in a great cavern under a ceiling of stone.
-- Each realm keeps its own ground, its water, its lava and its worn paths.
-- Built in chunks, the meadow first, so there is ground to stand on while the realms fill in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))

local Atlas = require(Shared:WaitForChild("Atlas"))
local Land = { done = false, chunksDone = 0, chunks = 0 }
local M = Enum.Material
local C = Color3.fromRGB

-- each biome's ground, in the browser game's order (see WorldData.biomes)
local BIOME_MAT = { M.Snow, M.Basalt, M.Sand, M.Mud, M.Salt, M.Sandstone, M.LeafyGrass, M.Slate, M.Grass, M.Basalt, M.Limestone, M.Asphalt }
local COLORS = {
	[M.Grass] = C(104, 168, 66), [M.Snow] = C(236, 242, 250), [M.Basalt] = C(64, 52, 50), [M.Sand] = C(226, 196, 134), [M.Mud] = C(78, 88, 58),
	[M.Salt] = C(196, 184, 230), [M.Sandstone] = C(196, 112, 72), [M.LeafyGrass] = C(64, 132, 54), [M.Slate] = C(92, 90, 104), [M.Limestone] = C(238, 228, 202),
	[M.Asphalt] = C(96, 74, 118), [M.Ground] = C(150, 118, 80), [M.Rock] = C(128, 124, 118), [M.Glacier] = C(190, 222, 240),
	[M.CrackedLava] = C(255, 110, 40),
}

local RES = 4 -- voxel size
local STEP = 8 -- heights are worked out every 8 studs and blended between
local CHUNK = 128 -- studs per chunk side

-- the worn paths, as segments in studs
local SEG, NONE = {}, {}
for _, p in ipairs(W.paths) do
	for i = math.floor((math.min(p[1], p[3]) - 8) / CHUNK), math.floor((math.max(p[1], p[3]) + 8) / CHUNK) do
		for k = math.floor((math.min(p[2], p[4]) - 8) / CHUNK), math.floor((math.max(p[2], p[4]) + 8) / CHUNK) do
			local key = i * 4096 + k
			SEG[key] = SEG[key] or {}
			table.insert(SEG[key], p)
		end
	end
end
local function nearPath(x, z)
	for _, s in ipairs(SEG[math.floor(x / CHUNK) * 4096 + math.floor(z / CHUNK)] or NONE) do
		local ax, az, bx, bz = s[1], s[2], s[3], s[4]
		if x > math.min(ax, bx) - 8 and x < math.max(ax, bx) + 8 and z > math.min(az, bz) - 8 and z < math.max(az, bz) + 8 then
			local vx, vz = bx - ax, bz - az
			local t = math.clamp(((x - ax) * vx + (z - az) * vz) / (vx * vx + vz * vz + 1e-6), 0, 1)
			local dx, dz = ax + vx * t - x, az + vz * t - z
			if dx * dx + dz * dz < 5.5 * 5.5 then
				return true
			end
		end
	end
	return false
end

-- where there is standing water, and how high
local LAKE = Ground.LAKE
local LAKE_R = (W.consts.LAKE_WR + 4) * 3
local function waterAt(x, z, h, bi, w)
	if (x - LAKE.X) ^ 2 + (z - LAKE.Z) ^ 2 < LAKE_R * LAKE_R and h < Ground.WATER_Y then
		return Ground.WATER_Y
	end
	if bi == 4 and w > 0.35 and h < Ground.SWAMP_Y then
		return Ground.SWAMP_Y
	end
	local r = math.sqrt(x * x + z * z)
	if (bi == 11 or r > 1380 * 3) and h < Ground.SEA_Y then
		return Ground.SEA_Y
	end
	return nil
end

local LAVA = W.lava
local function lavaAt(x, z)
	for _, p in ipairs(LAVA) do
		local dx, dz = x - p.pos.X, z - p.pos.Z
		if dx * dx + dz * dz < (p.r * 0.92) ^ 2 then
			return true
		end
	end
	return false
end

-- one chunk of one realm
local function buildChunk(T, cx, cz, ri)
	local realm = Ground.realms[ri]
	if not realm then
		return
	end
	local off = realm.offset
	local under = realm.kind == "under"
	local ox0, oz0 = cx - off.X, cz - off.Z
	-- heights of the browser game's world on a coarse grid, one cell of margin all round
	local n = CHUNK / STEP
	local hs = {}
	for i = -1, n + 1 do
		hs[i] = {}
		for k = -1, n + 1 do
			hs[i][k] = Ground.hOriginal(ox0 + i * STEP, oz0 + k * STEP,ri)
		end
	end
	local function hAt(x, z)
		local fx, fz = (x - ox0) / STEP, (z - oz0) / STEP
		local i, k = math.floor(fx), math.floor(fz)
		local tx, tz = fx - i, fz - k
		i, k = math.clamp(i, -1, n), math.clamp(k, -1, n)
		local a = hs[i][k] + (hs[i + 1][k] - hs[i][k]) * tx
		local b = hs[i][k + 1] + (hs[i + 1][k + 1] - hs[i][k + 1]) * tx
		return a + (b - a) * tz
	end
	local cols = CHUNK / RES
	local hmin, hmax = math.huge, -math.huge
	local col = {}
	local any = false
	for i = 1, cols do
		col[i] = {}
		for k = 1, cols do
			local x, z = ox0 + (i - 0.5) * RES, oz0 + (k - 0.5) * RES
			local inside,margin = Ground.inside(ri,x,z)
			local c = nil
			if inside then
				local h = hAt(x, z)
				local slope = math.max(math.abs(hAt(x + RES, z) - hAt(x - RES, z)), math.abs(hAt(x, z + RES) - hAt(x, z - RES))) / (2 * RES)
				local region = ri == 1 and Atlas.zone(x,z) or 0
				local bi,bw=0,0
				if ri~=1 then bi,bw=Ground.biomeOriginal(x,z) end
				local mat = (bi > 0 and bw > 0.5) and BIOME_MAT[bi] or M.Grass
				if bi > 0 and bw <= 0.5 and bw > 0.2 then
					mat = (math.noise(x / 40, z / 40) + bw - 0.35 > 0) and BIOME_MAT[bi] or M.Grass
				end
				if region>0 then mat=Atlas.zones[region][3] end
				if slope > 0.9 then
					mat = (bi == 1) and M.Glacier or M.Rock
				elseif region>0 and Atlas.roadDistance(x,z)<6 then
					mat=mat==M.Ground and M.Sandstone or M.Ground
				elseif region==0 and nearPath(x, z) then
					mat = (bi == 1 and bw > 0.5) and M.Snow or (bi == 3 and bw > 0.5) and M.Sandstone or M.Ground
				end
				if ri~=1 and lavaAt(x, z) then
					mat = M.CrackedLava
				end
				local water = waterAt(x, z, h, bi, bw)
				if region>0 and h<0 then water=0 end
				if water and (mat == M.Grass or mat == M.LeafyGrass) then
					mat = M.Mud
				end
				-- the island's edge falls away, and rock hangs underneath, deeper towards the middle
				local e = math.clamp((margin - 0.06) / 0.14, 0, 1)
				local top = h - (1 - e) ^ 2 * (under and 6 or 36)
				local depth = under and 12 or (10 + 70 * e + math.noise(x / 60, z / 60) * 14)
				c = { h = top + off.Y, lo = top - depth + off.Y, mat = mat, water = water and (water + off.Y), rock = top - 8 + off.Y }
				if under then
					-- the cavern roof, high and uneven, with a wall where the realm ends
					local ceil = h + 80 + math.noise(x / 110, z / 110) * 55 + (1 - e) * -40
					c.ceil = ceil + off.Y
					c.ceilTop = ceil + 26 + off.Y
				end
			elseif under and margin < 0.08 and x * x + z * z < (W.consts.PLAY_R * 3 + 90) ^ 2 then
				-- just outside a cavern: solid rock from below the floor to above the roof
				local h = hAt(x, z)
				c = { wall = true, lo = h - 30 + off.Y, h = h + 140 + off.Y }
			end
			col[i][k] = c
			if c then
				any = true
				hmin = math.min(hmin, c.lo)
				hmax = math.max(hmax, c.ceilTop or c.h, c.water or c.h)
			end
		end
	end
	if not any then
		return
	end
	local y0 = math.floor(hmin / RES) * RES
	local y1 = math.ceil((hmax + 1) / RES) * RES
	local ny = (y1 - y0) / RES
	local mats, occ = table.create(cols), table.create(cols)
	for i = 1, cols do
		local mi, oi = table.create(ny), table.create(ny)
		for j = 1, ny do
			mi[j] = table.create(cols, M.Air)
			oi[j] = table.create(cols, 0)
		end
		for k = 1, cols do
			local c = col[i][k]
			if c then
				for j = 1, ny do
					local yb = y0 + (j - 1) * RES
					if c.wall then
						if yb >= c.lo and yb < c.h then
							mi[j][k] = M.Rock
							oi[j][k] = 1
						end
					elseif yb + RES <= c.h then
						if yb + RES > c.lo then
							mi[j][k] = yb + RES <= c.rock and M.Rock or c.mat
							oi[j][k] = 1
						end
					elseif yb < c.h then
						mi[j][k] = c.mat
						oi[j][k] = math.clamp((c.h - yb) / RES, 0.05, 1)
					elseif c.water and yb < c.water then
						mi[j][k] = M.Water
						oi[j][k] = 1
					elseif c.ceil and yb + RES > c.ceil and yb < c.ceilTop then
						mi[j][k] = M.Rock
						oi[j][k] = yb >= c.ceil and 1 or math.clamp((yb + RES - c.ceil) / RES, 0.05, 1)
					end
				end
			end
		end
		mats[i], occ[i] = mi, oi
	end
	local region = Region3.new(Vector3.new(cx, y0, cz), Vector3.new(cx + CHUNK, y1, cz + CHUNK))
	T:WriteVoxels(region, RES, mats, occ)
end

-- Calls from camps, travel, respawns and the background builder share the same cache.
-- WriteVoxels is synchronous. Only successful writes (or verified empty chunks) are cached.
local built = {}
local function ensure(T, x, z, ri)
	local key = x * 65536 + z
	if built[key] then
		return true
	end
	local ok, err = pcall(buildChunk, T, x, z, ri)
	if ok then
		built[key] = true
	else
		warn("[Wizard Meadow] Land at " .. x .. ", " .. z .. " failed: " .. tostring(err))
	end
	return ok
end

local coloured = false
local function colours(T)
	if coloured then
		return
	end
	coloured = true
	for mat, c in pairs(COLORS) do
		pcall(function()
			T:SetMaterialColor(mat, c)
		end)
	end
end

-- the chunks of one realm, in the Roblox world's coordinates
local function chunksOf(ri)
	local r = Ground.realms[ri]
	local b, o = r.bbox, r.offset
	local list = {}
	if ri==1 then b={-1024,1024,-1024,1024} end
	for i = math.floor((b[1] + o.X) / CHUNK), math.floor((b[2] + o.X) / CHUNK) do
		for k = math.floor((b[3] + o.Z) / CHUNK), math.floor((b[4] + o.Z) / CHUNK) do
			table.insert(list, { i * CHUNK, k * CHUNK, ri })
		end
	end
	return list
end

function Land.build(onProgress)
	local T = workspace.Terrain
	colours(T)
	-- the meadow first, then each realm in the order you can reach them
	local order = {}
	for ri = 1, #Ground.realms do
		table.insert(order, ri)
	end
	table.sort(order, function(a, b)
		return (Ground.realms[a].unlock or 0) < (Ground.realms[b].unlock or 0)
	end)
	local list = {}
	for _, ri in ipairs(order) do
		for _, c in ipairs(chunksOf(ri)) do
			table.insert(list,c)
		end
	end
	Land.chunks = #list
	local t0 = os.clock()
	local failed = 0
	for idx, c in ipairs(list) do
		if not ensure(T, c[1], c[2], c[3]) then
			failed = failed + 1
		end
		Land.chunksDone = idx
		if onProgress and (idx % 64 == 0 or idx == #list) then
			onProgress(idx / #list)
		end
		if os.clock() - t0 > 0.006 then
			task.wait()
			t0 = os.clock()
		end
	end
	Land.done = failed == 0
end

-- Build the landing square first. The rest of the requested area is filled over several frames.
function Land.buildNear(center, radius)
	local T = workspace.Terrain
	colours(T)
	local ri = Ground.realmAt(center.X, center.Z)
	if not ri then
		return false
	end
	local ci, ck = math.floor(center.X / CHUNK), math.floor(center.Z / CHUNK)
	local ok = ensure(T, ci * CHUNK, ck * CHUNK, ri)
	local t0 = os.clock()
	for i = math.floor((center.X - radius) / CHUNK), math.floor((center.X + radius) / CHUNK) do
		for k = math.floor((center.Z - radius) / CHUNK), math.floor((center.Z + radius) / CHUNK) do
			ok = ensure(T, i * CHUNK, k * CHUNK, ri) and ok
			if os.clock() - t0 > 0.008 then
				task.wait()
				t0 = os.clock()
			end
		end
	end
	return ok
end

return Land
