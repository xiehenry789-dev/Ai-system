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

-- With streaming on, a player's machine only holds the world near them: before moving someone
-- far away, ask for the land there first (waits a few seconds at most)
function Util.streamTo(player, pos)
	pcall(function()
		player:RequestStreamAroundAsync(pos, 5)
	end)
end

-- The player's character root and humanoid, if alive.
function Util.alive(player)
	if not player or not player.Parent or not player:GetAttribute("Playing") or player:GetAttribute("InScene") or player:GetAttribute("Travelling") then
		return nil
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then
		return r, h
	end
	return nil
end

-- A single pending trip per wizard. All callers check the original character after streaming.
local trips = setmetatable({}, { __mode = "k" })
function Util.travel(player, root, to, facing, radius)
	if not root or not root.Parent or player.Character ~= root.Parent or not player.Parent then return false end
	if trips[player] == root then return false end
	trips[player] = root
	player:SetAttribute("Travelling", true)
	local anchored = root.Anchored
	root.Anchored = true
	local ok, landed = pcall(function()
		local Land = require(script.Parent.Land)
		if not Land.buildNear(to, radius or 240) then return false end
		Util.streamTo(player, to)
		if not player.Parent or not root.Parent or root.Parent ~= player.Character or trips[player] ~= root then return false end
		local hum = root.Parent:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false end
		root.CFrame = facing and CFrame.lookAt(to, to + facing) or CFrame.new(to)
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		return true
	end)
	if root.Parent then root.Anchored = anchored end
	if trips[player] == root then
		trips[player] = nil
		player:SetAttribute("Travelling", nil)
	end
	if not ok then warn("[Wizard Meadow] Travel failed " .. tostring(landed)) end
	return ok and landed
end

-- A blow landing on a player. Mid-roll (see Rest: the dodge gives a moment of safety) it passes
-- through. Returns whether it landed.
Util.safeUntil = setmetatable({}, { __mode = "k" })
function Util.hurt(hum, dmg)
	local player = hum.Parent and game:GetService("Players"):GetPlayerFromCharacter(hum.Parent)
	if player and (player:GetAttribute("InScene") or player:GetAttribute("Travelling") or not player:GetAttribute("Playing")) then return false end
	if player and (Util.safeUntil[player] or 0) > os.clock() then
		player:SetAttribute("Dodged", (player:GetAttribute("Dodged") or 0) + 1)
		return false
	end
	hum:TakeDamage(dmg)
	return true
end

-- ── the original game's looks ──
-- A marker says "build this model from the browser game here" (see client/Modules/Looks).
-- Stand-ins are the block-built versions; each player's game hides them once the original shows.
local CollectionService = game:GetService("CollectionService")
local nextId = 0

function Util.standIn(obj, id)
	local list = obj:IsA("BasePart") and { obj } or {}
	for _, d in ipairs(obj:GetDescendants()) do
		if d:IsA("BasePart") then
			list[#list + 1] = d
		end
	end
	for _, p in ipairs(list) do
		if p.Name ~= "Look" then
			p:SetAttribute("StandIn", id)
			CollectionService:AddTag(p, "WMStandIn")
		end
	end
end

-- opts: scale, dynamic (follows a moving part), center (cf is the middle, not the foot),
-- weldTo (stick to a moving part), usePart (mark an existing part), standIns (list of instances)
function Util.mark(group, name, cf, parent, opts)
	opts = opts or {}
	nextId = nextId + 1
	local id = "L" .. nextId
	local marker = opts.usePart or Util.part({ Name = "Look", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = cf, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = parent })
	if opts.weldTo then
		marker.Anchored = false
		marker.Massless = true
		Util.weld(opts.weldTo, marker)
	end
	marker:SetAttribute("Look", group .. "/" .. name)
	marker:SetAttribute("Scale", opts.scale or 1)
	marker:SetAttribute("Dynamic", opts.dynamic or opts.weldTo ~= nil)
	marker:SetAttribute("Center", opts.center or false)
	marker:SetAttribute("Id", id)
	CollectionService:AddTag(marker, "WMLook")
	for _, s in ipairs(opts.standIns or {}) do
		Util.standIn(s, id)
	end
	return marker, id
end

return Util
