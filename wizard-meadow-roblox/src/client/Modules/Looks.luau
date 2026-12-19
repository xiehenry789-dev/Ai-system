-- Builds the browser game's own models from the data packed inside the place (Shared/Looks),
-- using Roblox's EditableMesh, so nothing has to be imported. The server marks where each
-- model goes with an invisible "Look" part; this puts the model there and hides the
-- block-built stand-in around it. If building fails, the stand-ins simply stay visible.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = { failed = false }
local Models = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"))
local Bestiary=require(script.Parent:WaitForChild("Bestiary"))
local MonsterRig = require(script.Parent:WaitForChild("MonsterRig"))
local Shapes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shapes"))
local Mat = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mat"))
local placeRig
local DATA = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Looks")
local cache, data, building = {}, {}, {}

-- base64 to a buffer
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
		local b1, b2, b3 = math.floor(x / 65536) % 256, math.floor(x / 256) % 256, x % 256
		if o < len then buffer.writeu8(out, o, b1) end
		if o + 1 < len then buffer.writeu8(out, o + 1, b2) end
		if o + 2 < len then buffer.writeu8(out, o + 2, b3) end
		o = o + 3
	end
	return out
end

local function entry(group, name)
	if not data[group] then
		local m = DATA:FindFirstChild(group)
		data[group] = m and require(m) or {}
	end
	return data[group][name]
end

-- one mesh, built once; every use after that is a copy
local function build(group, name)
	local key = group .. "/" .. name
	if cache[key] ~= nil then
		return cache[key]
	end
	while building[key] do
		task.wait()
	end
	if cache[key] ~= nil then
		return cache[key]
	end
	building[key] = true
	local e = entry(group, name)
	local ok, result = false, nil
	if e then
		ok, result = pcall(function()
			local em = AssetService:CreateEditableMesh()
			-- Devices have different mesh budgets. Leave the built-in scenery visible at the limit.
			if not em then return nil end
			local buf = decode(e.data)
			local sz = e.size
			local half = sz / 2
			local ids, pos = table.create(e.verts), table.create(e.verts)
			for i = 0, e.verts - 1 do
				local p = Vector3.new(buffer.readu16(buf, i * 6) / 65535 * sz.X - half.X, buffer.readu16(buf, i * 6 + 2) / 65535 * sz.Y - half.Y, buffer.readu16(buf, i * 6 + 4) / 65535 * sz.Z - half.Z)
				pos[i] = p
				ids[i] = em:AddVertex(p)
			end
			local colors = {}
			for k, c in ipairs(e.palette) do
				colors[k - 1] = em:AddColor(Color3.fromRGB(c[1], c[2], c[3]), 1)
			end
			local tri0, col0 = e.verts * 6, e.verts * 6 + e.tris * 6
			for t = 0, e.tris - 1 do
				local a, b, c = buffer.readu16(buf, tri0 + t * 6), buffer.readu16(buf, tri0 + t * 6 + 2), buffer.readu16(buf, tri0 + t * 6 + 4)
				local f = em:AddTriangle(ids[a], ids[b], ids[c])
				local nrm = (pos[b] - pos[a]):Cross(pos[c] - pos[a])
				local nid = em:AddNormal(nrm.Magnitude > 1e-9 and nrm.Unit or Vector3.yAxis)
				em:SetFaceNormals(f, { nid, nid, nid })
				local cid = colors[buffer.readu8(buf, col0 + t)]
				em:SetFaceColors(f, { cid, cid, cid })
			end
			local okBox, part = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if not okBox then
				part = AssetService:CreateMeshPartAsync(Content.fromObject(em))
			end
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Size = sz
			part.Name = name
			return part
		end)
		if not ok then
			Looks.failed = true
			warn("[Wizard Meadow] could not build " .. key .. " from the original game: " .. tostring(result))
		end
	end
	cache[key] = ok and result or false
	building[key] = nil
	return cache[key]
end

-- a copy of one of the original game's models, or nil
function Looks.get(group, name)
	local t = build(group, name)
	return t and t:Clone() or nil
end

-- the model itself rather than a copy (for things built once, like the land), and the names in a group
function Looks.take(group, name)
	local t = build(group, name)
	cache[group .. "/" .. name] = nil
	return t or nil
end
function Looks.entries(group)
	entry(group, "")
	return data[group] or {}
end

-- build a model now so later copies are instant (and get first claim on mesh memory)
function Looks.warm(group, name)
	return build(group, name) and true or false
end

function Looks.size(group, name)
	local e = entry(group, name)
	return e and e.size
end

-- where the middle of a model sits relative to its original origin (its foot, or the windmill's hub)
function Looks.offset(group, name)
	local e = entry(group, name)
	return e and (e.min + e.size / 2) or Vector3.zero
end

-- ── markers from the server ──
local folder = Instance.new("Folder")
folder.Name = "OriginalLooks"
folder.Parent = workspace
local hidden, live, dynamic = {}, {}, {}
local standIns = {}

local savedTransparency = setmetatable({}, { __mode = "k" })
local function hideStandIn(p)
	if p:IsA("BasePart") then
		p.LocalTransparencyModifier = 1
	end
	for _, d in ipairs(p:GetChildren()) do
		if d:IsA("Decal") or d:IsA("Texture") then
			savedTransparency[d] = savedTransparency[d] or d.Transparency
			d.Transparency = 1
		end
	end
end

-- a monster: its parts, each on its own joint, moved by MonsterRig
local function hideFor(marker)
	local id = marker:GetAttribute("Id")
	hidden[id] = marker
	for _, p in ipairs(standIns[id] or {}) do
		if p.Parent then
			hideStandIn(p)
		end
	end
end
-- one of the browser game's shapes as ordinary Roblox parts (no EditableMesh, so it works on
-- every computer): returns a list of { part, offset } placed relative to its joint
local function shapeParts(sh, scale, hint)
	local kind, size, cf, color, glow, dir = sh[1], sh[2] * scale, sh[3], sh[4], sh[5], sh[6]
	cf = CFrame.new(cf.Position * scale) * cf.Rotation
	local out = {}
	local function make(props, offset, class)
		local p = Instance.new(class or "Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Mat.pick(color, glow, hint)
		if p.Material == Enum.Material.Glass then
			p.Transparency = 0.25
		end
		p.Color = color
		p.CastShadow = not glow and props.Size.Magnitude > 1.5
		for k, v in pairs(props) do
			p[k] = v
		end
		p.Parent = folder
		table.insert(out, { part = p, offset = offset })
		return p
	end
	local function round(sz, offset)
		local p = make({ Size = Vector3.new(math.max(sz.X, 0.05), math.max(sz.Y, 0.05), math.max(sz.Z, 0.05)) }, offset)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	local function cyl(height, diameter, offset)
		make({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(math.max(height, 0.05), math.max(diameter, 0.05), math.max(diameter, 0.05)) }, offset * CFrame.Angles(0, 0, math.pi / 2))
	end
	if kind == "box" then
		make({ Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05)) }, cf)
	elseif kind == "ball" then
		round(size, cf)
	elseif kind == "cyl" then
		cyl(size.Y, (size.X + size.Z) / 2, cf)
	elseif kind == "cone" then
		-- a cone as three stacked rings narrowing to the tip
		local h, d = size.Y, (size.X + size.Z) / 2
		local up = dir >= 0 and 1 or -1
		-- small cones (claws, crown points, spikes) get two rings: nobody can see the third
		local n = (h < 0.9 and d < 0.6) and 2 or 3
		for i = 0, n - 1 do
			local y = (-h / 2 + h * (i + 0.5) / n) * up
			cyl(h / n + 0.02, d * (1 - i / n) * 0.95, cf * CFrame.new(0, y, 0))
		end
	elseif kind == "wedge" then
		-- half of a flat triangle (wing skin): two wedges make any triangle
		make({ Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05)) }, cf, "WedgePart")
	elseif kind == "gem" then
		make({ Size = size * 0.62 }, cf * CFrame.Angles(math.pi / 4, 0, math.pi / 4))
	elseif kind == "ring" then
		-- a ring of boxes round the edge; small rings get fewer, longer boxes
		local r = size.X / 2
		local n = r < 1.2 and 7 or 10
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			make({ Size = Vector3.new(math.max(size.Y, 0.05), math.max(size.Y, 0.05), r * 6.6 / n) }, cf * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, -a, 0))
		end
	end
	return out
end

-- The faceted monster meshes (assets/WizardMonsters.glb), if they were imported into Studio and
-- put in ReplicatedStorage as "MonsterMeshes": one model per monster, a tiny "_o" cube at its
-- origin and one MeshPart per moving part, already where it sits on the monster at rest.
local function meshModel(name)
	local lib = ReplicatedStorage:FindFirstChild("MonsterMeshes")
	if not lib then
		return nil
	end
	local m = lib:FindFirstChild(name, true)
	if m and (m:IsA("Model") or m:IsA("Folder")) and m:FindFirstChild("_o", true) then
		return m
	end
	return nil
end

-- where each joint sits on the monster at rest
local function restFrames(def)
	local rest = {}
	for _ = 1, 8 do
		for _, p in ipairs(def.parts) do
			if not rest[p.name] then
				if p.name == "root" or not p.parent then
					rest[p.name] = CFrame.identity
				elseif rest[p.parent] then
					rest[p.name] = rest[p.parent] * p.joint
				end
			end
		end
	end
	return rest
end

local function meshParts(model, partName, rest, scale)
	local o = model:FindFirstChild("_o", true)
	local unit = o.Size.X / 0.1 -- however Studio scaled the import
	local out = {}
	for _, src in ipairs(model:GetDescendants()) do
		if src:IsA("MeshPart") and src.Name == partName then
			local p = src:Clone()
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Size = src.Size / unit * scale
			p.CastShadow = p.Size.Magnitude > 1.5
			local rel = o.CFrame:Inverse() * src.CFrame
			rel = CFrame.new(rel.Position / unit) * rel.Rotation
			local off = (rest or CFrame.identity):Inverse() * rel
			p.Parent = folder
			table.insert(out, { part = p, offset = CFrame.new(off.Position * scale) * off.Rotation })
		end
	end
	return out
end

placeRig = function(marker, name, group)
	local def = Models.Rigs[name]
	local shapes = Shapes[name] or {}
	local scale = marker:GetAttribute("Scale") or 1
	local hint = Mat.hint(name)
	local model = meshModel(name)
	local rest = model and restFrames(def)
	local built, any = {}, false
	for _, p in ipairs(def.parts) do
		local list, meshed = {}, false
		if model then
			local ok, got = pcall(meshParts, model, p.name, rest[p.name], scale)
			if ok then
				for _, it in ipairs(got) do
					table.insert(list, it)
					any, meshed = true, true
				end
			end
		end
		for _, sh in ipairs(shapes[p.name] or {}) do
			-- with the meshes, only the glowing bits are still made of parts
			if not meshed or sh[5] then
				for _, it in ipairs(shapeParts(sh, scale, hint)) do
					table.insert(list, it)
					any = true
				end
			end
		end
		built[p.name] = list
	end
	if not any or not marker.Parent then
		live[marker] = nil
		for _, list in pairs(built) do
			for _, m in ipairs(list) do
				m.part:Destroy()
			end
		end
		return
	end
	live[marker] = true
	MonsterRig.add(marker, def, built, scale)
	hideFor(marker)
end

local function unhide(p)
	if p:IsA("BasePart") then p.LocalTransparencyModifier = 0 end
	for _, d in ipairs(p:GetChildren()) do
		if savedTransparency[d] then
			d.Transparency = savedTransparency[d]
			savedTransparency[d] = nil
		end
	end
end

local function removeLook(marker)
	local item = live[marker]
	if not item then return end
	if item == true then MonsterRig.remove(marker) elseif typeof(item) == "Instance" then item:Destroy() end
	dynamic[marker], live[marker] = nil, nil
	local id = marker:GetAttribute("Id")
	if id and hidden[id] == marker then
		hidden[id] = nil
		for _, p in ipairs(standIns[id] or {}) do unhide(p) end
	end
end

local function place(marker)
	local spec = marker:GetAttribute("Look")
	if not spec or live[marker] then
		return
	end
	local group, name = string.match(spec, "^(%w+)/(.+)$")
	local token = {}
	live[marker] = token
	-- a monster with no designed model of its own gets one generated from its signature
	if group=="Monsters" and marker.Parent and marker.Parent:GetAttribute("Signature") and not (Models.Rigs and Models.Rigs[name]) then
		local def,built=Bestiary.make(marker.Parent,folder)
		MonsterRig.add(marker,def,built,1)
		live[marker]=true
		hideFor(marker)
		return
	end
	if Models.Rigs and Models.Rigs[name] and (Models.Rigs[name].group or "Monsters") == group then
		task.spawn(function()
			if live[marker] == token then placeRig(marker, name, group) end
		end)
		return
	end
	task.spawn(function()
		local look = Looks.get(group, name)
		if not look or not marker:IsDescendantOf(workspace) or live[marker] ~= token then
			if live[marker] ~= token then
				if look then look:Destroy() end
				return
			end
			live[marker] = nil
			if look then
				look:Destroy()
			end
			return
		end
		local scale = marker:GetAttribute("Scale") or 1
		look.Size = look.Size * scale
		-- exactly where the original stands: its middle, measured from the marker at its origin
		local offset = marker:GetAttribute("Center") and CFrame.identity or CFrame.new(Looks.offset(group, name) * scale)
		look.CFrame = marker.CFrame * offset
		look.Parent = folder
		live[marker] = look
		if marker:GetAttribute("Dynamic") then
			dynamic[marker] = { look = look, offset = offset }
		end
		hideFor(marker)
	end)
end

-- the stand-in parts for each id, so finding them never means searching every tagged part
local function addStandIn(p)
	local id = p:GetAttribute("StandIn")
	if id == nil then
		return
	end
	local list = standIns[id]
	if not list then
		list = {}
		standIns[id] = list
	end
	table.insert(list, p)
	if hidden[id] then
		hideStandIn(p)
	end
end
local function removeStandIn(p)
	local id = p:GetAttribute("StandIn")
	local list = standIns[id]
	if hidden[id] then unhide(p) end
	if list then
		local k = table.find(list, p)
		if k then
			table.remove(list, k)
			if #list == 0 then standIns[id] = nil end
		end
	end
end

function Looks.start()
	for _, p in ipairs(CollectionService:GetTagged("WMStandIn")) do
		addStandIn(p)
	end
	CollectionService:GetInstanceAddedSignal("WMStandIn"):Connect(addStandIn)
	CollectionService:GetInstanceRemovedSignal("WMStandIn"):Connect(removeStandIn)
	for _, m in ipairs(CollectionService:GetTagged("WMLook")) do
		place(m)
	end
	CollectionService:GetInstanceAddedSignal("WMLook"):Connect(place)
	CollectionService:GetInstanceRemovedSignal("WMLook"):Connect(removeLook)
	-- things that move (monsters, people, the windmill's sails) are followed every frame
	RunService.RenderStepped:Connect(function()
		for marker, d in pairs(dynamic) do
			d.look.CFrame = marker.CFrame * d.offset
		end
	end)
end

return Looks
