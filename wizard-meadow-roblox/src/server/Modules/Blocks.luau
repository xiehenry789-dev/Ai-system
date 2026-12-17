-- The browser game's buildings are made of blocks (walls, roofs, fences, camps, keeps, temples,
-- ruins): every one of them is here at the same place, size, angle and colour, so you can walk
-- round them and not through them. The trees, rocks and posts the browser game keeps you out of
-- get an invisible trunk each, so they stop you too. Everything else you see is drawn by each
-- player's game (client/Modules/Land).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local W = require(Shared:WaitForChild("WorldData"))
local Pieces = require(Shared:WaitForChild("WorldPieces"))
local Mat = require(Shared:WaitForChild("Mat"))

local Atlas = require(Shared:WaitForChild("Atlas"))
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

-- one of the browser game's shapes as ordinary parts (a cone is three stacked rings)
local KIND = { [0] = "box", "ball", "cyl", "cone", "gem", "ring" }
local function shape(folder, kind, cf, size, color, glow, up)
	local function make(props, at)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Mat.pick(color, glow, "scenery")
		p.Color = color
		p.CastShadow = not glow and size.Magnitude > 4
		for k, v in pairs(props) do
			p[k] = v
		end
		p.CFrame = at
		p.Parent = folder
		return p
	end
	local function v(x, y, z)
		return Vector3.new(math.max(x, 0.05), math.max(y, 0.05), math.max(z, 0.05))
	end
	if kind == "box" then
		make({ Size = v(size.X, size.Y, size.Z) }, cf)
	elseif kind == "ball" then
		local p = make({ Size = v(size.X, size.Y, size.Z) }, cf)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif kind == "cyl" then
		local d = (size.X + size.Z) / 2
		make({ Shape = Enum.PartType.Cylinder, Size = v(size.Y, d, d) }, cf * CFrame.Angles(0, 0, math.pi / 2))
	elseif kind == "cone" then
		local h, d = size.Y, (size.X + size.Z) / 2
		local dir = up and 1 or -1
		for i = 0, 2 do
			local w = d * (1 - i / 3) * 0.95
			make({ Shape = Enum.PartType.Cylinder, Size = v(h / 3 + 0.05, w, w) }, cf * CFrame.new(0, (-h / 2 + h * (i + 0.5) / 3) * dir, 0) * CFrame.Angles(0, 0, math.pi / 2))
		end
	elseif kind == "gem" then
		make({ Size = v(size.X * 0.62, size.Y * 0.62, size.Z * 0.62) }, cf * CFrame.Angles(math.pi / 4, 0, math.pi / 4))
	elseif kind == "ring" then
		local r = size.X / 2
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			make({ Size = v(size.Y, size.Y, r * 0.66) }, cf * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, -a, 0))
		end
	end
end

-- the trees, rocks, cacti, crystals, mushrooms, camps and stalls of the browser game, as parts
function Blocks.buildShapes()
	local Shapes = require(Shared:WaitForChild("WorldShapes"))
	local trial = require(Shared:WaitForChild("StarRules"))
	local folder = Instance.new("Folder")
	folder.Name = "Nature"
	folder.Parent = workspace
	local buf = decode(Shapes.data)
	for i = 0, Shapes.count - 1 do
		local o = i * Shapes.size
		local x, y, z = buffer.readi32(buf, o) / 64, buffer.readi32(buf, o + 4) / 64, buffer.readi32(buf, o + 8) / 64
		local sx, sy, sz = buffer.readu16(buf, o + 12) / 256, buffer.readu16(buf, o + 14) / 256, buffer.readu16(buf, o + 16) / 256
		local qx, qy, qz, qw = buffer.readi16(buf, o + 18) / 32767, buffer.readi16(buf, o + 20) / 32767, buffer.readi16(buf, o + 22) / 32767, buffer.readi16(buf, o + 24) / 32767
		local r, g, b, glow, kind, up = buffer.readu8(buf, o + 26), buffer.readu8(buf, o + 27), buffer.readu8(buf, o + 28), buffer.readu8(buf, o + 29), buffer.readu8(buf, o + 30), buffer.readu8(buf, o + 31)
		if not Atlas.near(x,z,10) and (x - trial.Center.X) ^ 2 + (z - trial.Center.Z) ^ 2 > (trial.Radius + 12) ^ 2 then
			shape(folder, KIND[kind] or "ball", CFrame.new(x, y, z, qx, qy, qz, qw), Vector3.new(sx, sy, sz), Color3.fromRGB(r, g, b), glow == 1, up == 1)
		end
		if i % 400 == 399 then
			task.wait()
		end
	end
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
		if Atlas.near(x,z,10) then p:Destroy() else p.Parent = solids end
		if p.Parent and h == 0 and rad < 6 then
			table.insert(Blocks.trees, { trunk = p, pos = Vector3.new(x, gy, z), scale = math.clamp(rad / 2.6, 0.6, 2) })
		end
	end
	return made
end

return Blocks
