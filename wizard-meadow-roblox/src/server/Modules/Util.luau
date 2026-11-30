-- Small helpers for building the world out of parts.
local Util = {}

-- A part with the given properties; anchored and smooth unless told otherwise.
function Util.part(props)
	local p = Instance.new(props.Class or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Class" and k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent or workspace
	return p
end

-- An upright cylinder standing on `base` (a Vector3 at its bottom centre).
function Util.cylinder(base, height, radius, props)
	props = props or {}
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, radius * 2, radius * 2)
	props.CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	return Util.part(props)
end

function Util.ball(center, radius, props)
	props = props or {}
	props.Shape = Enum.PartType.Ball
	props.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
	props.Position = center
	return Util.part(props)
end

function Util.weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
	return w
end

function Util.prompt(parent, action, object, hold, distance)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object or ""
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = distance or 9
	pp.RequiresLineOfSight = false
	-- drawn by the client, in the same style as the original game
	pp.Style = Enum.ProximityPromptStyle.Custom
	pp.Parent = parent
	return pp
end

function Util.folder(name, parent)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

function Util.pick(list)
	return list[math.random(1, #list)]
end

-- Ground height at (x, z): the top of whatever is below, or 0.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
function Util.groundY(x, z)
	groundParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), groundParams)
	return hit and hit.Position.Y or 0
end

-- The player's character root and humanoid, if alive.
function Util.alive(player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then
		return r, h
	end
	return nil
end

return Util
