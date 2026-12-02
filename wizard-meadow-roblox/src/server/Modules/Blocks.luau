-- The browser game's buildings are made of blocks (walls, roofs, fences, camps, keeps, temples,
-- ruins): every one of them is here at the same place, size, angle and colour, so you can walk
-- round them and not through them. The trees, rocks and posts the browser game keeps you out of
-- get an invisible trunk each, so they stop you too. Everything else you see is drawn by each
-- player's game (client/Modules/Land).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local W = require(Shared:WaitForChild("WorldData"))
local Pieces = require(Shared:WaitForChild("WorldPieces"))

local Blocks = { trees = {} }
local M = Enum.Material

local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC = {}
for i = 1, 64 do
	DEC[string.byte(ALPHA, i)] = i - 1
end
local function decode(s)
	local n = #s
	local pad = (string.sub(s, -2) == "==" and 2) or (string.sub(s, -1) == "=" and 1) or 0
	local len = math.floor(n / 4) * 3 - pad
	local out = buffer.create(len)
	local o = 0
	for i = 1, n, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local x = DEC[a] * 262144 + DEC[b] * 4096 + (DEC[c] or 0) * 64 + (DEC[d] or 0)
		if o < len then buffer.writeu8(out, o, math.floor(x / 65536) % 256) end
		if o + 1 < len then buffer.writeu8(out, o + 1, math.floor(x / 256) % 256) end
		if o + 2 < len then buffer.writeu8(out, o + 2, x % 256) end
		o = o + 3
	end
	return out
end

-- a rough material for a block from its colour, so wood looks like wood and stone like stone
local function materialFor(c)
	local h, s, v = c:ToHSV()
	if s < 0.18 then
		return v > 0.85 and M.SmoothPlastic or M.Slate
	end
	if h > 0.04 and h < 0.13 and s > 0.3 and v < 0.75 then
		return M.WoodPlanks
	end
	return M.SmoothPlastic
end

function Blocks.build()
	local folder = Instance.new("Folder")
	folder.Name = "Buildings"
	folder.Parent = workspace
	local buf = decode(Pieces.data)
	local size = Pieces.size
	local made = 0
	for i = 0, Pieces.count - 1 do
		local o = i * size
		local x, y, z = buffer.readi32(buf, o) / 64, buffer.readi32(buf, o + 4) / 64, buffer.readi32(buf, o + 8) / 64
		local hx, hy, hz = buffer.readu16(buf, o + 12) / 256, buffer.readu16(buf, o + 14) / 256, buffer.readu16(buf, o + 16) / 256
		local qx, qy, qz, qw = buffer.readi16(buf, o + 18) / 32767, buffer.readi16(buf, o + 20) / 32767, buffer.readi16(buf, o + 22) / 32767, buffer.readi16(buf, o + 24) / 32767
		local r, g, b, rubble = buffer.readu8(buf, o + 26), buffer.readu8(buf, o + 27), buffer.readu8(buf, o + 28), buffer.readu8(buf, o + 29)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(math.max(0.05, hx * 2), math.max(0.05, hy * 2), math.max(0.05, hz * 2))
		p.CFrame = CFrame.new(x, y, z, qx, qy, qz, qw)
		p.Color = Color3.fromRGB(r, g, b)
		p.Material = materialFor(p.Color)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = rubble == 0 or p.Size.Magnitude > 2.5
		p.Parent = folder
		made = made + 1
		if made % 600 == 0 then
			task.wait()
		end
	end
	-- trunks and rocks: invisible posts the right size
	local solids = Instance.new("Folder")
	solids.Name = "Solids"
	solids.Parent = workspace
	for _, s in ipairs(W.solids) do
		local x, gy, z, rad, h = s[1], s[2], s[3], s[4], s[5]
		local height = h > 0 and h or 18
		local p = Instance.new("Part")
		p.Name = h > 0 and "Post" or "Trunk"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.Transparency = 1
		p.CastShadow = false
		p.Size = Vector3.new(height, rad * 2, rad * 2)
		p.CFrame = CFrame.new(x, gy + height / 2 - 1, z) * CFrame.Angles(0, 0, math.rad(90))
		p.Parent = solids
		if h == 0 and rad < 6 then
			table.insert(Blocks.trees, { trunk = p, pos = Vector3.new(x, gy, z), scale = math.clamp(rad / 2.6, 0.6, 2) })
		end
	end
	return made
end

return Blocks
