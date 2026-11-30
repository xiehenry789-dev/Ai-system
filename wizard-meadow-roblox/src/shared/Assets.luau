-- The models exported from the browser game (tools/export_models.js) and imported into Studio
-- as three models named World, Monsters and Characters. This finds them, sizes each piece
-- exactly as it is in the original, and places it. If they have not been imported yet,
-- everything returns nil and the game builds its own stand-ins instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Models = require(script.Parent:WaitForChild("Models"))

local Assets = {}
local GROUPS = { "World", "Monsters", "Characters" }

-- the server gathers the imported models into ReplicatedStorage, wherever they were left
function Assets.collect()
	if not RunService:IsServer() then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("ImportedModels") or Instance.new("Folder")
	folder.Name = "ImportedModels"
	folder.Parent = ReplicatedStorage
	for _, g in ipairs(GROUPS) do
		if not folder:FindFirstChild(g) then
			local found = ReplicatedStorage:FindFirstChild(g) or workspace:FindFirstChild(g) or game:GetService("ServerStorage"):FindFirstChild(g)
			if found then
				found.Parent = folder
			end
		end
	end
end

local function source(group, name)
	local folder = ReplicatedStorage:FindFirstChild("ImportedModels")
	local root = folder and folder:FindFirstChild(group)
	if not root then
		return nil
	end
	local m = root:FindFirstChild(name, true)
	if m and (m:IsA("MeshPart") or m:IsA("Model")) then
		return m
	end
	return nil
end

function Assets.has(group, name)
	return source(group, name) ~= nil
end

function Assets.size(group, name)
	return Models.Sizes[group] and Models.Sizes[group][name]
end

-- a copy, anchored, sized exactly as in the original game; nil if it was never imported
function Assets.get(group, name)
	local src = source(group, name)
	if not src then
		return nil
	end
	local c = src:Clone()
	local want = Assets.size(group, name)
	if c:IsA("MeshPart") then
		if want then
			c.Size = want
		end
		c.Anchored = true
	else
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		if want then
			local _, size = c:GetBoundingBox()
			local k = want.Y / math.max(0.01, size.Y)
			if math.abs(k - 1) > 0.02 then
				c:ScaleTo(c:GetScale() * k)
			end
		end
	end
	return c
end

-- put a copy on the ground: `ground` is a CFrame at the foot of where it should stand
function Assets.place(obj, ground, parent)
	if obj:IsA("MeshPart") then
		obj.CFrame = ground * CFrame.new(0, obj.Size.Y / 2, 0)
	else
		local box, size = obj:GetBoundingBox()
		local rel = box:ToObjectSpace(obj:GetPivot())
		obj:PivotTo(ground * CFrame.new(0, size.Y / 2, 0) * rel)
	end
	obj.Parent = parent or workspace
	return obj
end

-- every BasePart in it (a MeshPart is its own only part)
function Assets.parts(obj)
	if obj:IsA("BasePart") then
		return { obj }
	end
	local out = {}
	for _, d in ipairs(obj:GetDescendants()) do
		if d:IsA("BasePart") then
			out[#out + 1] = d
		end
	end
	return out
end

-- height of a copy
function Assets.height(obj)
	if obj:IsA("BasePart") then
		return obj.Size.Y
	end
	local _, size = obj:GetBoundingBox()
	return size.Y
end

return Assets
