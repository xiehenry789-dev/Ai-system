-- Build the persistent, interactive sites. The client grows the decorative forest nearby.
local shared = game:GetService("ReplicatedStorage").Shared
local A, Ground = require(shared.Atlas), require(shared.Ground)
local U, Living = require(script.Parent.Util), require(script.Parent.Living)
local NPC, Village = require(script.Parent.NPC), require(script.Parent.Village)
local V, C, M = Vector3.new, Color3.fromRGB, Enum.Material
local cf, rot = CFrame.new, CFrame.Angles
local rock, trim, wood = C(83,84,98), C(202,184,144), C(89,55,45)
local glow, linen = C(255,204,102), C(249,229,185)
local Frontier = {}

-- ── a market town ──
-- The browser game's own houses (walk in: door, hearth, bed, often someone at home) round a
-- cobbled square with a well, a market stall and its trader, lanterns that light at dusk and
-- bunting strung between them; a banner in the region's colours by each door, kitchen gardens,
-- woodpiles and crates between the houses, a fence round the edge with gaps for the roads, and
-- a signpost where each road leaves. The client makes the cloth stir in the wind (tag WMFlag).
local Houses = require(script.Parent.Houses)
local World = require(script.Parent.World)
local CollectionService = game:GetService("CollectionService")

local function flag(p)
	CollectionService:AddTag(p, "WMFlag")
	return p
end

local function signText(part, text)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.CanvasSize = Vector2.new(300, 70)
		g.Parent = part
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.Font = Enum.Font.Fantasy
		t.TextScaled = true
		t.TextColor3 = C(40, 24, 12)
		t.Parent = g
	end
end

-- the name of the place at the far end of a road from a town
local function placeNear(p)
	local best, bd = nil, 60
	for _, o in ipairs(A.sites) do
		if o.realm == 1 then
			local d = (Vector3.new(o.pos.X, 0, o.pos.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
			if d < bd then
				best, bd = o, d
			end
		end
	end
	if best then
		return best.name
	end
	if p.Magnitude < 900 then
		return "Meadowvale"
	end
	return nil
end

local function village(s, at, folder, zone, tint, roofC)
	local rng = Random.new(s.zone * 7919)
	local yaw = s.zone * 0.42
	local base = cf(at) * rot(0, yaw, 0)
	local stoneC = C(150, 146, 138):Lerp(zone[4], 0.15)
	local function part(props)
		props.Parent = props.Parent or folder
		return U.part(props)
	end
	local function onRoad(p, w)
		return A.roadDistance(p.X, p.Z) < w
	end
	-- the square
	U.cylinder(at + V(0, -0.9, 0), 1, 21, { Color = stoneC, Material = M.Cobblestone, Parent = folder })
	for i = 1, 24 do
		local a = i * math.pi / 12
		part({ CFrame = cf(at) * rot(0, a, 0) * cf(0, 0, 21.3), Size = V(5.4, 0.7, 1.2), Color = stoneC:Lerp(C(90, 86, 80), 0.4), Material = M.Slate })
	end
	-- the well in the middle, the browser game's own over a stand-in
	local wf = U.folder("WellParts", folder)
	U.cylinder(at, 3, 4, { Material = M.Cobblestone, Color = C(130, 126, 120), Parent = wf })
	U.cylinder(at + V(0, 2.2, 0), 1, 3.2, { Material = M.Glass, Color = C(40, 90, 130), Transparency = 0.3, Parent = wf })
	for _, sx in ipairs({ -1, 1 }) do
		U.part({ Size = V(0.6, 7, 0.6), CFrame = base * cf(sx * 3.4, 5.5, 0), Material = M.Wood, Color = C(90, 60, 38), Parent = wf })
	end
	U.part({ Size = V(9, 0.8, 6), CFrame = base * cf(0, 9, 0), Material = M.WoodPlanks, Color = roofC, Parent = wf })
	U.mark("World", "Well", base, folder, { standIns = { wf } })
	-- lanterns round the square, and bunting between them
	local posts = {}
	for i = 1, 6 do
		local a = (i + 0.5) * math.pi / 3
		local p = (base * rot(0, a, 0) * cf(0, 0, 23.5)).Position
		if not onRoad(p, 4) then
			World.addLantern(p, folder)
			table.insert(posts, p)
		end
	end
	local bunting = { tint, linen, roofC:Lerp(linen, 0.3), tint:Lerp(C(255, 255, 255), 0.4) }
	for i = 1, #posts do
		local a, b = posts[i] + V(0, 7.6, 0), posts[i % #posts + 1] + V(0, 7.6, 0)
		if (a - b).Magnitude < 30 then
			local n = math.floor((a - b).Magnitude / 2.2)
			for k = 1, n - 1 do
				local f = k / n
				local p = a:Lerp(b, f) - V(0, math.sin(f * math.pi) * 1.6, 0)
				local look = cf(p, p + (b - a).Unit) * rot(0, math.pi / 2, 0)
				-- a pennant: a thin wedge hanging point down
				U.part({ Class = "WedgePart", Size = V(0.08, 1.3, 1.1), CFrame = look * cf(0, -0.65, 0) * rot(math.pi, 0, 0), Color = bunting[k % #bunting + 1], Material = M.Fabric, CanCollide = false, CanQuery = false, Parent = folder })
			end
			U.part({ Size = V(0.08, 0.08, (a - b).Magnitude), CFrame = cf(a:Lerp(b, 0.5) - V(0, 0.9, 0), b - V(0, 0.9, 0)), Color = C(70, 56, 40), CanCollide = false, CanQuery = false, Parent = folder })
		end
	end
	for _, p in ipairs(folder:GetChildren()) do
		if p:IsA("WedgePart") then
			flag(p)
		end
	end
	-- the houses, doors to the square, clear of the roads
	local houses = {}
	-- every clear spot round the square, then up to five of them, as evenly spread as they go
	local spots = {}
	for _, dist in ipairs({ 48, 54 }) do
		for k = 0, 71 do
			local f = base * rot(0, k * math.pi / 36, 0) * cf(0, 0, -dist)
			if not onRoad(f.Position, 17) and not onRoad((f * cf(0, 0, 11)).Position, 6) then
				table.insert(spots, f)
			end
		end
	end
	local chosen = {}
	for _ = 1, 5 do
		-- the spot farthest from the houses already placed (the first one: the first clear spot)
		local best, bd = nil, 0
		for _, f in ipairs(spots) do
			local d = math.huge
			for _, h in ipairs(chosen) do
				d = math.min(d, (h.Position - f.Position).Magnitude)
			end
			if d > bd then
				best, bd = f, d
			end
		end
		if not best or bd < 27 then
			break
		end
		table.insert(chosen, best)
	end
	for i, frame in ipairs(chosen) do
		local ok, h = pcall(Houses.build, frame, folder, { noResident = i > 2 })
		if ok and h then
			table.insert(houses, frame)
		else
			warn("[Wizard Meadow] " .. s.name .. " house failed: " .. tostring(h))
		end
	end
	for n, frame in ipairs(houses) do
		-- a banner by the door, hanging from a bar on a pole
		local side = n % 2 == 0 and 1 or -1
		local pole = frame * cf(side * 7.5, 0, 13)
		part({ CFrame = pole * cf(0, 5.5, 0), Size = V(0.45, 11, 0.45), Color = wood, Material = M.Wood })
		part({ CFrame = pole * cf(-side * 1.4, 10.6, 0), Size = V(3.4, 0.3, 0.3), Color = wood, Material = M.Wood })
		local banner = flag(part({ CFrame = pole * cf(-side * 1.4, 8.3, 0), Size = V(2.6, 4.4, 0.12), Color = tint, Material = M.Fabric, CanCollide = false, CanQuery = false }))
		-- a badge on the banner; it is the banner's child, and the client swings children with it
		U.part({ CFrame = pole * cf(-side * 1.4, 8.6, -0.1) * rot(0, 0, math.pi / 4), Size = V(1.2, 1.2, 0.05), Color = linen, Material = M.Fabric, CanCollide = false, CanQuery = false, Parent = banner })
		-- crates and a barrel by the wall, or a woodpile
		local by = frame * cf(-side * 13.5, 0, 6)
		if rng:NextNumber() < 0.5 then
			part({ CFrame = by * cf(0, 1.1, 0) * rot(0, rng:NextNumber(-0.3, 0.3), 0), Size = V(2.2, 2.2, 2.2), Color = C(150, 110, 66), Material = M.WoodPlanks })
			part({ CFrame = by * cf(0.3, 2.9, 0.2) * rot(0, 0.5, 0), Size = V(1.5, 1.4, 1.5), Color = C(170, 128, 80), Material = M.WoodPlanks })
			U.cylinder((by * cf(0, 0, 2.8)).Position, 2.6, 1.1, { Color = C(120, 78, 44), Material = M.Wood, Parent = folder })
		else
			for row = 0, 2 do
				for k = 0, 3 - row do
					part({ Shape = Enum.PartType.Cylinder, CFrame = by * cf(0, 0.55 + row * 0.95, (k - (3 - row) / 2) * 1.05), Size = V(4, 1, 1), Color = C(118, 82, 52):Lerp(C(160, 120, 80), rng:NextNumber()), Material = M.Wood })
				end
			end
		end
	end
	-- kitchen gardens between the houses
	local function clearOfHouses(p, r)
		for _, h in ipairs(houses) do
			if (h.Position - p).Magnitude < r then
				return false
			end
		end
		return true
	end
	local gardens = 0
	for i = 0, 11 do
		local g = base * rot(0, i * math.pi / 6 + 0.26, 0) * cf(0, 0, -41)
		if gardens < 3 and not onRoad(g.Position, 12) and clearOfHouses(g.Position, 19) then
			gardens = gardens + 1
			part({ CFrame = g * cf(0, -0.3, 0), Size = V(10, 0.9, 6), Color = C(96, 66, 42), Material = M.Ground })
			for row = -1, 1 do
				for k = -2, 2 do
					local c = row == 0 and C(232, 120, 60) or C(86, 150, 60)
					part({ Shape = Enum.PartType.Ball, CFrame = g * cf(k * 1.9, 0.55, row * 1.8), Size = V(1.1, 1.1, 1.1), Color = c:Lerp(C(255, 255, 255), rng:NextNumber(0, 0.15)), Material = M.SmoothPlastic, CanCollide = false })
				end
			end
			for _, z in ipairs({ -3.4, 3.4 }) do
				part({ CFrame = g * cf(0, 0.8, z), Size = V(10.6, 0.25, 0.25), Color = wood, Material = M.Wood })
			end
		end
	end
	-- shade trees round the edge (the browser game's own trees) and flowers round the well
	local leafy = { C(88, 150, 70), C(110, 162, 72), C(76, 134, 66) }
	for i = 1, 10 do
		local a = i * math.pi / 5 + rng:NextNumber(-0.15, 0.15)
		local p = base * rot(0, a, 0) * cf(0, 0, -rng:NextNumber(58, 63))
		local clear = not onRoad(p.Position, 10)
		for _, h in ipairs(houses) do
			if (h.Position - p.Position).Magnitude < 17 then
				clear = false
			end
		end
		if clear then
			local scale = rng:NextNumber(0.85, 1.2)
			local tf = U.folder("TreeParts", folder)
			U.cylinder(p.Position, 9 * scale, 0.9 * scale, { Color = C(110, 80, 56), Material = M.Wood, Parent = tf })
			U.ball(p.Position + V(0, 13 * scale, 0), 6 * scale, { Color = leafy[rng:NextInteger(1, 3)], Material = M.LeafyGrass, CanCollide = false, Parent = tf })
			U.mark("World", "Tree" .. rng:NextInteger(1, 4), p * rot(0, rng:NextNumber(0, 6.28), 0), folder, { scale = scale, standIns = { tf } })
		end
	end
	local petals = { C(244, 120, 160), C(250, 214, 90), C(170, 130, 240), C(255, 255, 255), tint }
	for i = 1, 18 do
		local a = i * math.pi / 9
		local p = base * rot(0, a, 0) * cf(0, 0, -6.2)
		if not onRoad(p.Position, 3) then
			part({ CFrame = p * cf(0, 0.15, 0), Size = V(1.8, 0.5, 1.2), Color = C(84, 120, 56), Material = M.Grass, CanCollide = false })
			part({ Shape = Enum.PartType.Ball, CFrame = p * cf(0, 0.6, 0), Size = V(0.7, 0.7, 0.7), Color = petals[i % #petals + 1], Material = M.SmoothPlastic, CanCollide = false })
		end
	end
	-- the market: a striped stall, its trader, produce, sacks and barrels
	local stall = base * cf(-15, 0, -12) * rot(0, math.pi * 0.2, 0)
	for _, k in ipairs({ -1, 1 }) do
		part({ CFrame = stall * cf(k * 6, 4.5, -2), Size = V(0.7, 9, 0.7), Color = wood, Material = M.Wood })
		part({ CFrame = stall * cf(k * 6, 3.5, 2.5), Size = V(0.7, 7, 0.7), Color = wood, Material = M.Wood })
	end
	for j = -3, 3 do
		flag(part({ CFrame = stall * cf(j * 1.8, 8, 0.3) * rot(-0.22, 0, 0), Size = V(1.8, 0.25, 6.4), Color = j % 2 == 0 and linen or tint, Material = M.Fabric, CanCollide = false }))
	end
	part({ CFrame = stall * cf(0, 1.6, 3), Size = V(11, 3.2, 2.2), Color = C(132, 92, 56), Material = M.WoodPlanks })
	local fruit = { C(214, 58, 48), C(246, 180, 52), C(122, 176, 60), C(140, 70, 150) }
	for k = -4, 4 do
		part({ Shape = Enum.PartType.Ball, CFrame = stall * cf(k * 1.1, 3.6, 3 + (k % 2) * 0.5), Size = V(0.9, 0.9, 0.9), Color = fruit[(k + 5) % 4 + 1], Material = M.SmoothPlastic, CanCollide = false })
	end
	for k = 0, 2 do
		part({ Shape = Enum.PartType.Ball, CFrame = stall * cf(7.5 + k * 0.4, 1, 2 - k * 1.4), Size = V(2, 2, 2), Color = C(200, 176, 128), Material = M.Fabric })
	end
	U.cylinder((stall * cf(-8, 0, 1)).Position, 2.8, 1.2, { Color = C(110, 72, 40), Material = M.Wood, Parent = folder })
	NPC.standing((stall * cf(0, 0, 0.5)).Position, (stall * cf(0, 0, 10)).Position, s.name .. " trader", "Merchant", "Trade", function(p)
		Village.openShop(p, s.name)
	end)
	-- people about the square
	for _ = 1, 2 do
		pcall(NPC.villager, at, 20)
	end
	-- the fence, with gaps where the roads come in, and a signpost at each gap
	local signed = {}
	for i = 0, 71 do
		local a0, a1 = i * math.pi / 36, (i + 1) * math.pi / 36
		local p0 = at + V(math.sin(a0) * 68, 0, math.cos(a0) * 68)
		local p1 = at + V(math.sin(a1) * 68, 0, math.cos(a1) * 68)
		local mid = (p0 + p1) / 2
		if onRoad(mid, 9) then
			-- where a road leaves: one signpost per road
			local key
			for _, u in ipairs(A.roads) do
				local here = (Vector3.new(u[1], 0, u[2]) - Vector3.new(s.pos.X, 0, s.pos.Z)).Magnitude < 2 and Vector3.new(u[3], 0, u[4])
					or (Vector3.new(u[3], 0, u[4]) - Vector3.new(s.pos.X, 0, s.pos.Z)).Magnitude < 2 and Vector3.new(u[1], 0, u[2])
				if here then
					local dir = (here - Vector3.new(s.pos.X, 0, s.pos.Z)).Unit
					local out = (Vector3.new(mid.X, 0, mid.Z) - Vector3.new(s.pos.X, 0, s.pos.Z)).Unit
					if dir:Dot(out) > 0.97 then
						key = here
					end
				end
			end
			if key and not signed[tostring(key)] then
				signed[tostring(key)] = true
				local name = placeNear(key)
				if name then
					local sp = mid + (mid - at).Unit:Cross(Vector3.yAxis) * 7
					part({ CFrame = cf(sp + V(0, 4.5, 0)), Size = V(0.6, 9, 0.6), Color = wood, Material = M.Wood })
					local arm = part({ CFrame = cf(sp + V(0, 7.6, 0), sp + V(0, 7.6, 0) + (key - Vector3.new(at.X, 0, at.Z)) * V(1, 0, 1)) * rot(0, math.pi / 2, 0) * cf(2.6, 0, 0),
						Size = V(5.6, 1.3, 0.3), Color = C(150, 112, 72), Material = M.WoodPlanks })
					signText(arm, name)
				end
			end
		else
			local d = (p1 - p0)
			local mid0 = cf(mid, mid + d)
			part({ CFrame = cf(p0 + V(0, 1.6, 0)), Size = V(0.5, 3.2, 0.5), Color = wood, Material = M.Wood })
			for _, y in ipairs({ 1.2, 2.5 }) do
				part({ CFrame = mid0 * cf(0, y, 0), Size = V(0.22, 0.32, d.Magnitude + 0.3), Color = C(128, 92, 60), Material = M.Wood })
			end
		end
	end
end

local function build(s, parent, camp)
	local at = Ground.at(s.pos)
	local base = cf(at)
	local folder = U.folder(s.name,parent)
	local zone = A.zones[s.zone]
	local tint = zone[5]
	local roof = tint:Lerp(C(44,30,58),0.44)
	local function block(frame,x,y,z,w,h,d,col,mat,turn)
		return U.part({CFrame=frame*cf(x,y,z)*(turn or cf()), Size=V(w,h,d),
			Color=col, Material=mat or M.Slate, Parent=folder})
	end
	local function disc(y,h,r,col,mat)
		U.cylinder(at+V(0,y,0),h,r,{Color=col, Material=mat or M.Slate,Parent=folder})
	end
	local function orb(x,y,z,r,col)
		U.ball(at+V(x,y,z),r,{Color=col,Material=M.Neon,CanCollide=false,Parent=folder})
	end
	local function column(frame,x,z,h)
		block(frame,x,1,z,5,4,5,rock)
		block(frame,x,h/2,z,3,h,3,trim,M.Marble)
		block(frame,x,h,z,4.5,2,4.5,rock)
		block(frame,x,h-2,z,3.4,0.6,3.4,tint,M.Neon)
	end
	if s.vault then
		require(script.Parent.Expeditions).build(s.vault,folder)
		return
	elseif s.kind=="Village" then
		village(s, at, folder, zone, tint, roof)
		return
	elseif s.kind=="Camp" then
		for _,k in ipairs({-1,1}) do
			block(base,k*3,3,-17,11,1,13,roof,M.Fabric,rot(0,0,-k*0.95))
			block(base,16*k,6,-13,0.7,15,0.7,wood,M.Wood)
			block(base,13*k,11,-13,6,4,0.3,tint,M.Fabric)
		end
		disc(-1,2,3,rock)
		orb(0,1.7,0,1.6,C(255,116,48))
		camp(s.enemy,at,3,12,{name=s.name,level=s.level})
		return
	elseif s.kind=="Belfry" then
		for _,x in ipairs({-7,7}) do for _,z in ipairs({-7,7}) do column(base,x,z,34) end end
		for j=0,4 do block(base,0,35+j*2,0,22-4*j,2,22-4*j,roof) end
		disc(21,13,4,glow,M.Metal)
		disc(20,2,6,glow,M.Metal)
		orb(0,19,0,1.8,tint)
	elseif s.kind=="Orrery" then
		disc(-2,4,11,rock)
		disc(2,6,3,trim)
		orb(0,15,0,4,glow)
		for j=-1,1,2 do
			local ring=base*cf(0,15,0)*rot(0,0,j*0.6)
			for i=1,12 do
				block(ring*rot(0,i*math.pi/6,0),0,0,12+j,0.8,0.8,7,j==1 and tint or trim,M.Metal)
			end
		end
	elseif s.kind=="Aqueduct" then
		for i=-2,2 do
			column(base,i*11,0,20)
			block(base,i*11,18,0,7,4,6,trim)
		end
		block(base,0,22,0,51,3,8,rock)
		for _,k in ipairs({-1,1}) do block(base,0,22,k*4,49,0.65,0.4,tint,M.Neon) end
	elseif s.kind=="Beacon" then
		for i=0,5 do disc(i*6-1,6,10-i, i%2==0 and trim or roof) end
		disc(35,2,9,rock)
		orb(0,41,0,4,glow)
		for j=1,4 do block(base*rot(0,j*math.pi/2,0),0,41,6,1,10,1,wood,M.Wood) end
		disc(46,2,8,roof)
	elseif s.kind=="Sanctum" then
		for j=1,10 do column(base*rot(0,j*math.pi/5,0),0,-15,j%3==0 and 9 or 19) end
		disc(-1,3,7,trim)
		orb(0,6,0,3,tint)
	elseif s.kind=="Spire" then
		for i=1,7 do
			local a=i*math.pi*2/7
			local f=base*rot(0,a,0)*cf(0,0,8)
			local h=14+i*3
			block(f,0,h/2,0,5,h+5,5,tint,M.Glass,rot(-0.27,0,0))
			block(f,0,h*0.7,-1.5,1,h*0.8,1,linen,M.Neon,rot(-0.27,0,0))
		end
		orb(0,38,0,4,tint)
	elseif s.kind=="Terrace" then
		for i=0,7 do block(base,0,i*3,0,34-i*4,3,34-i*4,i%2==0 and trim or rock) end
		orb(0,25,0,2.5,tint)
	else
		for _,k in ipairs({-1,1}) do column(base,k*10,0,24) end
		block(base,0,26,0,29,3,7,roof)
		block(base,0,28,0,34,1,8,trim)
		block(base,0,23,0,4,4,4,tint,M.Neon,rot(0,0,math.pi/4))
	end
	Living.addWorldChest(at+V(0,0,21),0,A.school(s))
end

function Frontier.build(camp)
	local parent=U.folder("Frontier",workspace)
	require(script.Parent.Expeditions).markets()
	for i,s in ipairs(A.sites) do
		if not s.gate then build(s,parent,camp) end
		if i%6==0 then task.wait() end
	end
end
return Frontier
