-- Cloth in the wind: banners, bunting, awnings and pennants (anything the server tags WMFlag)
-- swing on their top edge in gusts, on this computer only, and only near the camera. A flag's
-- own child parts (a badge on a banner) swing with it.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Perf = require(script.Parent:WaitForChild("Perf"))

local Ambient = {}
local flags = {}
local camera = workspace.CurrentCamera

local function add(p)
	if not p:IsA("BasePart") or flags[p] then
		return
	end
	local rest = p.CFrame
	-- swing from whichever end is higher in the world
	local up = rest.UpVector.Y >= 0 and 1 or -1
	local pivot = rest * CFrame.new(0, up * p.Size.Y / 2, 0)
	local kids = {}
	for _, c in ipairs(p:GetChildren()) do
		if c:IsA("BasePart") then
			table.insert(kids, { part = c, rel = pivot:Inverse() * c.CFrame })
		end
	end
	flags[p] = {
		pivot = pivot,
		rel = pivot:Inverse() * rest,
		kids = kids,
		-- thin awning strips barely lift; hanging cloth swings
		amp = p.Size.Y < 0.6 and 0.05 or 0.16,
		phase = (rest.Position.X * 0.37 + rest.Position.Z * 0.23) % 6.283,
	}
end
local function remove(p)
	flags[p] = nil
end

function Ambient.start()
	for _, p in ipairs(CollectionService:GetTagged("WMFlag")) do
		add(p)
	end
	CollectionService:GetInstanceAddedSignal("WMFlag"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("WMFlag"):Connect(remove)
	local parts, cfs = {}, {}
	local skip = 0
	RunService.RenderStepped:Connect(function()
		-- every frame normally, every other one in low graphics
		skip = skip + 1
		if Perf.low and skip % 2 == 0 then
			return
		end
		local t = os.clock()
		local cam = camera.CFrame.Position
		local reach = Perf.low and 110 or 220
		-- the wind comes in gusts: a slow swell under a quicker flutter
		local gust = 0.65 + 0.35 * math.sin(t * 0.37) * math.sin(t * 0.23 + 1)
		local n = 0
		for p, f in pairs(flags) do
			if (f.pivot.Position - cam).Magnitude < reach then
				local a = (math.sin(t * 2.1 + f.phase) * 0.7 + math.sin(t * 5.3 + f.phase * 2) * 0.3) * f.amp * gust
				local twist = math.sin(t * 1.3 + f.phase) * 0.05 * gust
				local swing = f.pivot * CFrame.Angles(a, twist, a * 0.25)
				n = n + 1
				parts[n], cfs[n] = p, swing * f.rel
				for _, k in ipairs(f.kids) do
					if k.part.Parent then
						n = n + 1
						parts[n], cfs[n] = k.part, swing * k.rel
					end
				end
			end
		end
		for i = n + 1, #parts do
			parts[i], cfs[i] = nil, nil
		end
		if n > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return Ambient
