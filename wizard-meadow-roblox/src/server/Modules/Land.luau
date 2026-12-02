-- The land itself: the browser game's whole world as Roblox terrain, from the same height
-- formula (Shared/Ground): the meadow, the twelve biomes round it, the lake, the swamp's pools,
-- the sea beyond the Coral Coast and the mountain wall at the edge. Each biome gets its own
-- ground, steep slopes turn to rock, and the paths are worn into the grass.
-- Built in chunks, nearest the tower first, so the meadow is ready while the far lands fill in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))

local Land = { done = false, chunksDone = 0, chunks = 0 }
local M = Enum.Material
local C = Color3.fromRGB

-- each biome's ground, in the browser game's order (see WorldData.biomes)
local BIOME_MAT = { M.Snow, M.Basalt, M.Sand, M.Mud, M.Salt, M.Sandstone, M.LeafyGrass, M.Slate, M.Grass, M.Basalt, M.Limestone, M.Asphalt }
local COLORS = {
	[M.Grass] = C(104, 168, 66), [M.Snow] = C(236, 242, 250), [M.Basalt] = C(64, 52, 50), [M.Sand] = C(226, 196, 134), [M.Mud] = C(78, 88, 58),
	[M.Salt] = C(196, 184, 230), [M.Sandstone] = C(196, 112, 72), [M.LeafyGrass] = C(64, 132, 54), [M.Slate] = C(92, 90, 104), [M.Limestone] = C(238, 228, 202),
	[M.Asphalt] = C(96, 74, 118), [M.Ground] = C(150, 118, 80), [M.Rock] = C(128, 124, 118), [M.Glacier] = C(190, 222, 240), [M.Mud] = C(78, 88, 58),
	[M.CrackedLava] = C(255, 110, 40),
}

local RES = 4 -- voxel size
local STEP = 8 -- heights are worked out every 8 studs and blended between
local CHUNK = 128 -- studs per chunk side
local R = Ground.RADIUS + 360 -- out past the edge, where the mountains close the world in

-- the worn paths, as segments in studs
local SEG = {}
for _, p in ipairs(W.paths) do
	table.insert(SEG, { p[1], p[2], p[3], p[4] })
end
local function nearPath(x, z)
	for _, s in ipairs(SEG) do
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
local function waterAt(x, z, h)
	if (x - LAKE.X) ^ 2 + (z - LAKE.Z) ^ 2 < LAKE_R * LAKE_R and h < Ground.WATER_Y then
		return Ground.WATER_Y
	end
	local bi, w = Ground.biome(x, z)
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

local function buildChunk(T, cx, cz)
	-- heights on a coarse grid, one cell of margin all round for slopes
	local n = CHUNK / STEP
	local hs = {}
	for i = -1, n + 1 do
		hs[i] = {}
		for k = -1, n + 1 do
			hs[i][k] = Ground.h(cx + i * STEP, cz + k * STEP)
		end
	end
	local function hAt(x, z)
		local fx, fz = (x - cx) / STEP, (z - cz) / STEP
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
	for i = 1, cols do
		col[i] = {}
		for k = 1, cols do
			local x, z = cx + (i - 0.5) * RES, cz + (k - 0.5) * RES
			local h = hAt(x, z)
			local slope = math.max(math.abs(hAt(x + RES, z) - hAt(x - RES, z)), math.abs(hAt(x, z + RES) - hAt(x, z - RES))) / (2 * RES)
			local lo = math.min(hAt(x + RES, z), hAt(x - RES, z), hAt(x, z + RES), hAt(x, z - RES), h)
			local bi, bw = Ground.biome(x, z)
			local mat = (bi > 0 and bw > 0.5) and BIOME_MAT[bi] or M.Grass
			if bi > 0 and bw <= 0.5 and bw > 0.2 then
				-- the edge of a biome: its ground in patches
				mat = (math.noise(x / 40, z / 40) + bw - 0.35 > 0) and BIOME_MAT[bi] or M.Grass
			end
			if slope > 0.9 then
				mat = (bi == 1) and M.Glacier or M.Rock
			elseif nearPath(x, z) then
				mat = (bi == 1 and bw > 0.5) and M.Snow or (bi == 3 and bw > 0.5) and M.Sandstone or M.Ground
			end
			if lavaAt(x, z) then
				mat = M.CrackedLava
			end
			local water = waterAt(x, z, h)
			if water and (mat == M.Grass or mat == M.LeafyGrass) then
				mat = M.Mud
			end
			col[i][k] = { h = h, lo = lo - 10, mat = mat, water = water }
			hmin = math.min(hmin, lo - 10)
			hmax = math.max(hmax, water or h, h)
		end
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
			for j = 1, ny do
				local yb = y0 + (j - 1) * RES
				if yb + RES <= c.h then
					if yb + RES > c.lo then
						mi[j][k] = c.mat
						oi[j][k] = 1
					end
				elseif yb < c.h then
					mi[j][k] = c.mat
					oi[j][k] = math.clamp((c.h - yb) / RES, 0.05, 1)
				elseif c.water and yb < c.water then
					mi[j][k] = M.Water
					oi[j][k] = 1
				end
			end
		end
		mats[i], occ[i] = mi, oi
	end
	local region = Region3.new(Vector3.new(cx, y0, cz), Vector3.new(cx + CHUNK, y1, cz + CHUNK))
	T:WriteVoxels(region, RES, mats, occ)
end

function Land.build(onProgress)
	local T = workspace.Terrain
	for mat, c in pairs(COLORS) do
		pcall(function()
			T:SetMaterialColor(mat, c)
		end)
	end
	-- every chunk inside the world's edge, nearest the start first
	local list = {}
	local start = W.places.start.pos
	local half = math.ceil(R / CHUNK)
	for i = -half, half - 1 do
		for k = -half, half - 1 do
			local cx, cz = i * CHUNK, k * CHUNK
			local mx, mz = cx + CHUNK / 2, cz + CHUNK / 2
			if mx * mx + mz * mz < (R + CHUNK) ^ 2 then
				table.insert(list, { cx, cz, (mx - start.X) ^ 2 + (mz - start.Z) ^ 2 })
			end
		end
	end
	table.sort(list, function(a, b)
		return a[3] < b[3]
	end)
	Land.chunks = #list
	local t0 = os.clock()
	for idx, c in ipairs(list) do
		local ok, err = pcall(buildChunk, T, c[1], c[2])
		if not ok then
			warn("[Wizard Meadow] land chunk " .. c[1] .. "," .. c[2] .. " failed: " .. tostring(err))
		end
		Land.chunksDone = idx
		if onProgress then
			onProgress(idx / #list)
		end
		if os.clock() - t0 > 0.05 then
			task.wait()
			t0 = os.clock()
		end
	end
	Land.done = true
end

-- the meadow round the tower, built straight away so players can stand on it at once
function Land.buildNear(center, radius)
	local T = workspace.Terrain
	for mat, c in pairs(COLORS) do
		pcall(function()
			T:SetMaterialColor(mat, c)
		end)
	end
	local half = math.ceil(radius / CHUNK)
	local ci, ck = math.floor(center.X / CHUNK), math.floor(center.Z / CHUNK)
	for i = ci - half, ci + half do
		for k = ck - half, ck + half do
			pcall(buildChunk, T, i * CHUNK, k * CHUNK)
		end
	end
end

return Land
