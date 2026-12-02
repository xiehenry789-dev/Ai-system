-- Houses you can walk into: a hinged door, a plank floor, a bed, a hearth with a real fire,
-- a table with stools you can sit on, drawers to search, and often someone who lives there.
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local NPC = require(script.Parent.NPC)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Models = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Models"))

local Houses = { list = {} }
local C = Color3.fromRGB
local M = Enum.Material
local W, D, H, T = 24, 20, 12, 1 -- width, depth, wall height, wall thickness

local WALLS = { C(222, 212, 192), C(206, 196, 176), C(230, 222, 204) }
local ROOFS = { C(160, 64, 48), C(70, 84, 120), C(120, 80, 50) }
local BLANKETS = { C(150, 58, 46), C(58, 90, 138), C(90, 122, 58), C(138, 106, 42) }

-- `cf` is the house centre on the ground; the door faces the house's local +Z.
-- one of the browser game's own houses, imported as a mesh: it already has its walls, roof and the
-- furniture inside; here it gets invisible walls, a door that opens, solid furniture and its prompts
local HOUSE_NAMES = { "House1", "House2", "House3", "House4" }
local function buildFromMesh(cf, folder, opts)
	local name = opts.model or HOUSE_NAMES[math.random(1, #HOUSE_NAMES)]
	local meta = Models.Houses[name]
	if not meta then
		return nil
	end
	local f = Instance.new("Model")
	f.Name = "House"
	f.Parent = folder
	local standIn = Instance.new("Folder")
	standIn.Name = "StandIn"
	standIn.Parent = f
	local wallC, roofC = Util.pick(WALLS), Util.pick(ROOFS)
	local Wd, Dd, Tk, ix, iz = meta.W, meta.D, meta.Tk, meta.ix, meta.iz
	local wallH = 7.6
	local function wall(size, lpos)
		return Util.part({ Size = size, CFrame = cf * CFrame.new(lpos), Material = M.Brick, Color = wallC, Parent = standIn })
	end
	-- invisible walls, with a gap for the door in the front (+Z)
	local dw, dh = 3.3, 5.4
	local side = (Wd - dw) / 2
	wall(Vector3.new(side, wallH, Tk), Vector3.new(-(dw / 2 + side / 2), wallH / 2, Dd / 2 - Tk / 2))
	wall(Vector3.new(side, wallH, Tk), Vector3.new(dw / 2 + side / 2, wallH / 2, Dd / 2 - Tk / 2))
	wall(Vector3.new(dw, wallH - dh, Tk), Vector3.new(0, dh + (wallH - dh) / 2, Dd / 2 - Tk / 2))
	wall(Vector3.new(Wd, wallH, Tk), Vector3.new(0, wallH / 2, -Dd / 2 + Tk / 2))
	wall(Vector3.new(Tk, wallH, Dd), Vector3.new(-Wd / 2 + Tk / 2, wallH / 2, 0))
	wall(Vector3.new(Tk, wallH, Dd), Vector3.new(Wd / 2 - Tk / 2, wallH / 2, 0))
	wall(Vector3.new(Wd, 1, Dd), Vector3.new(0, wallH + 0.5, 0))
	local rise = Dd * 0.38
	local back = Util.part({ Class = "WedgePart", Size = Vector3.new(Wd + 1, rise, Dd / 2 + 0.6), CFrame = cf * CFrame.new(0, wallH + 1 + rise / 2, -Dd / 4 - 0.3), Material = M.Slate, Color = roofC, Parent = standIn })
	local front = Util.part({ Class = "WedgePart", Size = Vector3.new(Wd + 1, rise, Dd / 2 + 0.6), CFrame = cf * CFrame.new(0, wallH + 1 + rise / 2, Dd / 4 + 0.3) * CFrame.Angles(0, math.pi, 0), Material = M.Slate, Color = roofC, Parent = standIn })
	-- the door, the same wood as the original's, hinged on its left and swinging inward
	local hinge = cf * CFrame.new(-dw / 2, 0, Dd / 2 - Tk / 2)
	local closed = hinge * CFrame.new(dw / 2, dh / 2, 0)
	local open = hinge * CFrame.Angles(0, math.rad(100), 0) * CFrame.new(dw / 2, dh / 2, 0)
	local door = Util.part({ Name = "Door", Size = Vector3.new(dw - 0.1, dh - 0.1, 0.25), CFrame = closed, Material = M.WoodPlanks, Color = C(107, 68, 38), Parent = f })
	for _, y in ipairs({ -1.6, 1.8 }) do
		local band = Util.part({ Size = Vector3.new(dw - 0.3, 0.3, 0.1), CFrame = closed * CFrame.new(0, y, -0.18), Material = M.Wood, Color = C(74, 46, 24), Anchored = false, CanCollide = false, Massless = true, Parent = door })
		Util.weld(door, band)
	end
	local isOpen = false
	local doorPrompt = Util.prompt(door, "Open", "Door", 0, 8)
	doorPrompt.Triggered:Connect(function()
		isOpen = not isOpen
		doorPrompt.ActionText = isOpen and "Close" or "Open"
		TweenService:Create(door, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = isOpen and open or closed }):Play()
	end)
	-- solid furniture, where the original puts it
	local function solid(x0, z0, x1, z1, top)
		local p = wall(Vector3.new(x1 - x0, top, z1 - z0), Vector3.new((x0 + x1) / 2, top / 2, (z0 + z1) / 2))
		p.Material = M.WoodPlanks
		p.Color = C(120, 82, 50)
		return p
	end
	local bx, bz = meta.bed[1], meta.bed[2]
	local hx, hz = meta.hearth[1], meta.hearth[2]
	local dx, dz = meta.drawers[1], meta.drawers[2]
	local tx, tz = 0.85 * 3, 0.15 * 3
	solid(bx - 1.5, bz - 3, bx + 1.5, bz + 2.85, 1.6)
	solid(hx - 1, hz - 2.1, ix + 0.3, hz + 2.1, 3.3)
	solid(tx - 1.75, tz - 2.6, tx + 1.75, tz + 2.6, 2.4)
	solid(dx - 0.8, dz - 1.4, dx + 0.9, dz + 1.4, 2.6)
	solid(ix - 2, iz - 2, ix + 0.3, iz + 0.3, 2.3)
	-- stools you can sit on
	local seats = {}
	for _, sz in ipairs({ -1, 1 }) do
		local seat = Util.part({ Class = "Seat", Size = Vector3.new(1.1, 0.2, 1.1), CFrame = cf * CFrame.new(tx, 1.4, tz + sz * 2.05) * CFrame.Angles(0, sz < 0 and math.pi or 0, 0), Transparency = 1, Parent = f })
		seats[#seats + 1] = seat
	end
	-- the hearth burns
	local logs = Util.part({ Size = Vector3.new(1, 0.5, 1.4), CFrame = cf * CFrame.new(hx, 0.7, hz), Transparency = 1, CanCollide = false, Parent = f })
	local fire = Instance.new("Fire")
	fire.Size = 2.4
	fire.Heat = 4
	fire.Parent = logs
	local glow = Instance.new("PointLight")
	glow.Color = C(255, 160, 80)
	glow.Range = 18
	glow.Brightness = 1.6
	glow.Shadows = false
	glow.Parent = logs
	local firePrompt = Util.prompt(logs, "Put out", "Fire", 0, 7)
	firePrompt.Triggered:Connect(function()
		fire.Enabled = not fire.Enabled
		glow.Enabled = fire.Enabled
		firePrompt.ActionText = fire.Enabled and "Put out" or "Light"
	end)
	local house = { cf = cf, model = f, ix = ix, iz = iz, bedTop = cf * CFrame.new(bx, 1.65, bz), seats = seats, door = door, greeted = {},
		spots = { hearth = (cf * CFrame.new(hx - 2.4, 0, hz)).Position, window = (cf * CFrame.new(Wd / 4, 0, -iz + 1.6)).Position, rug = (cf * CFrame.new(-1, 0, -0.2)).Position,
			drawers = (cf * CFrame.new(dx + 2, 0, dz)).Position, bedside = (cf * CFrame.new(bx + 2.4, 0, bz + 1)).Position } }
	Houses.furnishPrompts(house, Util.part({ Size = Vector3.one, CFrame = cf * CFrame.new(bx + 1.6, 1.5, bz), Transparency = 1, CanCollide = false, Parent = f }),
		Util.part({ Size = Vector3.one, CFrame = cf * CFrame.new(dx + 0.9, 1.5, dz), Transparency = 1, CanCollide = false, Parent = f }))
	-- the original house, furniture and all, over the stand-in
	Util.mark("World", name, cf, f, { standIns = { standIn } })
	if not opts.noResident and math.random() < 0.65 then
		house.resident = NPC.resident(house)
	end
	Houses.list[#Houses.list + 1] = house
	return house
end

function Houses.build(cf, folder, opts)
	opts = opts or {}
	local fromMesh = buildFromMesh(cf, folder, opts)
	if fromMesh then
		return fromMesh
	end
	local f = Instance.new("Model")
	f.Name = "House"
	f.Parent = folder
	local wallC, roofC = Util.pick(WALLS), Util.pick(ROOFS)
	local function put(size, lpos, props)
		props = props or {}
		props.Size = size
		props.CFrame = cf * CFrame.new(lpos)
		props.Parent = props.Parent or f
		if not props.Material then
			props.Material = M.Brick
			props.Color = props.Color or wallC
		end
		return Util.part(props)
	end
	-- floor
	put(Vector3.new(W, 1, D), Vector3.new(0, 0.5, 0), { Material = M.WoodPlanks, Color = C(140, 96, 60) })
	-- front wall with a doorway (5 wide, 8 tall)
	local dw, dh = 5, 8
	local side = (W - dw) / 2
	put(Vector3.new(side, H, T), Vector3.new(-(dw / 2 + side / 2), H / 2 + 1, D / 2 - T / 2))
	put(Vector3.new(side, H, T), Vector3.new(dw / 2 + side / 2, H / 2 + 1, D / 2 - T / 2))
	put(Vector3.new(dw, H - dh, T), Vector3.new(0, dh + (H - dh) / 2 + 1, D / 2 - T / 2))
	-- back wall with two windows
	local wy0, wy1, ww = 4, 8, 4
	put(Vector3.new(W, wy0, T), Vector3.new(0, wy0 / 2 + 1, -D / 2 + T / 2))
	put(Vector3.new(W, H - wy1, T), Vector3.new(0, wy1 + (H - wy1) / 2 + 1, -D / 2 + T / 2))
	local cols = { -W / 2, -W / 4 - ww / 2, -W / 4 + ww / 2, W / 4 - ww / 2, W / 4 + ww / 2, W / 2 }
	for k = 1, 5, 2 do
		local x0, x1 = cols[k], cols[k + 1]
		put(Vector3.new(x1 - x0, wy1 - wy0, T), Vector3.new((x0 + x1) / 2, (wy0 + wy1) / 2 + 1, -D / 2 + T / 2))
	end
	-- side walls
	put(Vector3.new(T, H, D), Vector3.new(-W / 2 + T / 2, H / 2 + 1, 0))
	put(Vector3.new(T, H, D), Vector3.new(W / 2 - T / 2, H / 2 + 1, 0))
	-- the roof: two wedges meeting at the ridge
	local rise = 7
	put(Vector3.new(W + 2, rise, D / 2 + 1), Vector3.new(0, H + 1 + rise / 2, -D / 4 - 0.5), { Class = "WedgePart", Material = M.Slate, Color = roofC })
	local front = put(Vector3.new(W + 2, rise, D / 2 + 1), Vector3.new(0, H + 1 + rise / 2, D / 4 + 0.5), { Class = "WedgePart", Material = M.Slate, Color = roofC })
	front.CFrame = front.CFrame * CFrame.Angles(0, math.pi, 0)
	-- chimney
	put(Vector3.new(3, 8, 3), Vector3.new(W / 2 - 3, H + rise, -2), { Material = M.Cobblestone, Color = C(120, 112, 104) })

	-- the door, hinged on its left edge; it swings inward
	local hinge = cf * CFrame.new(-dw / 2, 1, D / 2 - T / 2)
	local closed = hinge * CFrame.new(dw / 2, dh / 2, 0)
	local open = hinge * CFrame.Angles(0, math.rad(100), 0) * CFrame.new(dw / 2, dh / 2, 0)
	local door = Util.part({ Name = "Door", Size = Vector3.new(dw - 0.1, dh - 0.1, 0.6), CFrame = closed, Material = M.WoodPlanks, Color = C(110, 70, 40), Parent = f })
	local knob = Util.part({ Size = Vector3.new(0.4, 0.4, 1), CFrame = closed * CFrame.new(dw / 2 - 0.8, 0, 0), Material = M.Metal, Color = C(40, 38, 36), Anchored = false, CanCollide = false, Massless = true, Parent = door })
	Util.weld(door, knob)
	local isOpen = false
	local doorPrompt = Util.prompt(door, "Open", "Door", 0, 9)
	doorPrompt.Triggered:Connect(function()
		isOpen = not isOpen
		doorPrompt.ActionText = isOpen and "Close" or "Open"
		TweenService:Create(door, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = isOpen and open or closed }):Play()
	end)

	-- furniture, in house-local studs (x across, z from the back wall at -D/2 to the door at +D/2)
	local ix, iz = W / 2 - T, D / 2 - T
	-- bed against the back wall
	local bx, bz = -ix + 3, -iz + 4.5
	put(Vector3.new(5, 1.4, 9), Vector3.new(bx, 1.7, bz), { Material = M.WoodPlanks, Color = C(80, 52, 34) })
	put(Vector3.new(4.6, 0.8, 8.6), Vector3.new(bx, 2.8, bz), { Material = M.Fabric, Color = C(236, 226, 206) })
	put(Vector3.new(4.8, 0.3, 5.4), Vector3.new(bx, 3.3, bz + 1.6), { Material = M.Fabric, Color = Util.pick(BLANKETS) })
	put(Vector3.new(3.2, 0.6, 1.6), Vector3.new(bx, 3.4, bz - 3.3), { Material = M.Fabric, Color = C(244, 238, 226) })
	put(Vector3.new(5, 4, 0.5), Vector3.new(bx, 3, bz - 4.5), { Material = M.WoodPlanks, Color = C(80, 52, 34) })
	local bedTop = cf * CFrame.new(bx, 3.6, bz)
	local bedPrompt = { Parent = put(Vector3.new(1, 1, 1), Vector3.new(bx + 2.8, 3, bz), { Transparency = 1, CanCollide = false, Material = M.SmoothPlastic }) }
	-- hearth on the right wall, with a real fire
	local hx, hz = ix - 1.6, -2
	put(Vector3.new(3.2, 0.6, 6.4), Vector3.new(hx, 1.3, hz), { Material = M.Cobblestone, Color = C(110, 106, 104) })
	put(Vector3.new(3.2, 5, 1), Vector3.new(hx, 3.5, hz - 2.7), { Material = M.Cobblestone, Color = C(120, 114, 110) })
	put(Vector3.new(3.2, 5, 1), Vector3.new(hx, 3.5, hz + 2.7), { Material = M.Cobblestone, Color = C(120, 114, 110) })
	put(Vector3.new(3.6, 1, 6.8), Vector3.new(hx, 6.4, hz), { Material = M.Cobblestone, Color = C(100, 96, 94) })
	local logs = put(Vector3.new(1.6, 0.8, 2.6), Vector3.new(hx - 0.3, 2, hz), { Material = M.Wood, Color = C(70, 44, 26) })
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Parent = logs
	local glow = Instance.new("PointLight")
	glow.Color = C(255, 160, 80)
	glow.Range = 26
	glow.Brightness = 1.6
	glow.Shadows = false
	glow.Parent = logs
	local firePrompt = Util.prompt(logs, "Put out", "Fire", 0, 8)
	firePrompt.Triggered:Connect(function()
		fire.Enabled = not fire.Enabled
		glow.Enabled = fire.Enabled
		firePrompt.ActionText = fire.Enabled and "Put out" or "Light"
	end)
	-- table and two stools you can actually sit on
	local tx, tz = 4, 1
	put(Vector3.new(6, 0.4, 3.6), Vector3.new(tx, 4.4, tz), { Material = M.WoodPlanks, Color = C(150, 104, 64) })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			put(Vector3.new(0.4, 3.2, 0.4), Vector3.new(tx + sx * 2.6, 2.6, tz + sz * 1.4), { Material = M.Wood, Color = C(90, 60, 38) })
		end
	end
	local seats = {}
	for _, sz in ipairs({ -1, 1 }) do
		local seat = put(Vector3.new(1.8, 0.4, 1.8), Vector3.new(tx, 2.6, tz + sz * 3.2), { Class = "Seat", Material = M.WoodPlanks, Color = C(150, 104, 64) })
		seat.CFrame = cf * CFrame.new(tx, 2.6, tz + sz * 3.2) * CFrame.Angles(0, sz < 0 and math.pi or 0, 0)
		put(Vector3.new(1.4, 1.6, 1.4), Vector3.new(tx, 1.6, tz + sz * 3.2), { Material = M.Wood, Color = C(90, 60, 38) })
		seats[#seats + 1] = seat
	end
	put(Vector3.new(0.9, 0.9, 0.9), Vector3.new(tx - 1, 5.05, tz), { Shape = Enum.PartType.Ball, Material = M.SmoothPlastic, Color = C(140, 90, 60) })
	-- drawers by the door
	local dx, dz = -ix + 1.4, iz - 3.5
	local drawers = put(Vector3.new(2.6, 4.4, 4.6), Vector3.new(dx, 3.2, dz), { Material = M.WoodPlanks, Color = C(130, 88, 54) })
	for k = 0, 2 do
		put(Vector3.new(0.1, 1, 4), Vector3.new(dx + 1.32, 2 + k * 1.35, dz), { Material = M.Wood, Color = C(80, 52, 34) })
	end
	-- a barrel and a rug
	Util.cylinder((cf * CFrame.new(ix - 1.6, 1, iz - 1.6)).Position, 4, 1.5, { Material = M.WoodPlanks, Color = C(120, 80, 46), Parent = f })
	put(Vector3.new(8, 0.1, 6), Vector3.new(-2, 1.05, -1), { Material = M.Fabric, Color = Util.pick({ C(140, 58, 58), C(58, 74, 122), C(106, 90, 42) }) })

	local house = { cf = cf, model = f, ix = ix, iz = iz, bedTop = bedTop, seats = seats, door = door, greeted = {} }
	Houses.furnishPrompts(house, bedPrompt.Parent, drawers)
	-- a little under two thirds of homes have someone in
	if not opts.noResident and math.random() < 0.65 then
		house.resident = NPC.resident(house)
	end
	Houses.list[#Houses.list + 1] = house
	return house
end

-- the bed (sleep until morning) and the drawers (search once a day)
function Houses.furnishPrompts(house, bedPart, drawerPart)
	local searchedDay = {}
	local drawerPrompt = Util.prompt(drawerPart, "Search", "Drawers", 0.6, 8)
	drawerPrompt.Triggered:Connect(function(player)
		local day = math.floor(workspace.DistributedGameTime / (20 * 60))
		if searchedDay[player] == day then
			Net.notify(player, "Nothing left but socks.", C(232, 220, 192))
			return
		end
		searchedDay[player] = day
		local r = math.random()
		local Progress = require(script.Parent.Progress)
		if r < 0.5 then
			Progress.addGold(player, math.random(2, 10))
		elseif r < 0.7 then
			local _, hum = Util.alive(player)
			if hum then
				hum.Health = hum.MaxHealth
			end
			Net.notify(player, "A small bottle of something red. You drink it. You feel much better.", C(255, 140, 140))
		else
			Net.notify(player, Util.pick(Config.DrawerFinds), C(232, 220, 192))
		end
	end)
	-- sleeping: heal fully, and at night skip to morning
	Util.prompt(bedPart, "Sleep", "Bed", 0, 8).Triggered:Connect(function(player)
		local night = Lighting.ClockTime < 6.2 or Lighting.ClockTime > 19.2
		Net.get("Fade"):FireClient(player, 1.4)
		task.delay(1.4, function()
			local _, hum = Util.alive(player)
			if hum then
				hum.Health = hum.MaxHealth
			end
			if night then
				Lighting.ClockTime = 7
			end
			Net.notify(player, night and "You sleep soundly, and wake with the sun." or "You nap for a while. It helps.", C(255, 217, 160))
		end)
	end)
end

-- is this world point inside the house?
function Houses.contains(house, pos)
	local l = house.cf:PointToObjectSpace(pos)
	return math.abs(l.X) < house.ix and math.abs(l.Z) < house.iz and l.Y > -2 and l.Y < H + 2
end

-- notice when someone walks in, so whoever lives there can say hello
function Houses.watch()
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in ipairs(Players:GetPlayers()) do
				local root = Util.alive(player)
				for _, house in ipairs(Houses.list) do
					local inside = root and Houses.contains(house, root.Position)
					if inside and not house.greeted[player] then
						house.greeted[player] = true
						if house.resident then
							NPC.greet(house.resident, player)
						end
					elseif not inside and house.greeted[player] then
						house.greeted[player] = nil
					end
				end
			end
		end
	end)
end

return Houses
