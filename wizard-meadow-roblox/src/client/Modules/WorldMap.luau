-- The world map (M), like the browser game's: the whole land drawn from its own heights and
-- biomes, with every village, camp, guardian's lair, waystone and landmark marked, the names of
-- the twelve lands, and you. Scroll to zoom, drag to move, click a blue waystone to travel to it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))
local Config = require(Shared:WaitForChild("Config"))

local Guide = require(script.Parent.Guide)
local WorldMap = { open = false }
local player = Players.LocalPlayer
local C = Color3.fromRGB
local Atlas = require(Shared:WaitForChild("Atlas"))
local Weather = require(script.Parent.Weather)
local EXTENT = Atlas.extent -- studs from the middle to the map's edge
local RES = 256

-- the colour of each land on the map
local LAND = { C(232, 238, 246), C(92, 66, 60), C(226, 198, 138), C(88, 104, 70), C(186, 172, 226), C(200, 120, 80), C(70, 140, 60), C(98, 96, 112), C(132, 182, 104), C(78, 60, 58), C(236, 226, 196), C(116, 88, 140) }
local MEADOW = C(118, 176, 82)
local WATER = C(56, 120, 168)
local LAVA = C(255, 120, 40)

local function new(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

-- the map picture: colours worked out from the land, a few rows at a time
local sea=C(19,35,53)
local function colourAt(x,z,isles)
	if not isles then
		if not Ground.inside(1,x,z) then return sea end
		local h=Ground.hOriginal(x,z,1)
		local region=Atlas.zones[Atlas.zone(x,z)]
		if (region and h<0) or (not region and (x-Ground.LAKE.X)^2+(z-Ground.LAKE.Z)^2<((W.consts.LAKE_WR+4)*3)^2 and h<Ground.WATER_Y) then return WATER end
		if Atlas.roadDistance(x,z)<20 then return C(224,204,145) end
		local shade=math.clamp((h-Ground.hOriginal(x-24,z-24,1))*0.023,-0.38,0.32)
		return (region and region[4] or MEADOW):Lerp(shade>0 and C(255,249,212) or sea,math.abs(shade))
	end
	local owner,margin=Ground.assign(x/3,z/3)
	if owner==1 or margin<0.06 or x*x+z*z>(W.consts.PLAY_R*3)^2 then return sea end
	local h = Ground.hOriginal(x, z)
	local bi, w = Ground.biomeOriginal(x, z)
	local col = bi > 0 and MEADOW:Lerp(LAND[bi], math.clamp(w * 1.6, 0, 1)) or MEADOW
	local lake = Ground.LAKE
	if ((x - lake.X) ^ 2 + (z - lake.Z) ^ 2 < ((W.consts.LAKE_WR + 4) * 3) ^ 2 and h < Ground.WATER_Y) or (bi == 4 and w > 0.35 and h < Ground.SWAMP_Y) or ((bi == 11 or x * x + z * z > (1380 * 3) ^ 2) and h < Ground.SEA_Y) then
		col = WATER
	end
	for _, p in ipairs(W.lava) do
		if (x - p.pos.X) ^ 2 + (z - p.pos.Z) ^ 2 < p.r * p.r then
			col = LAVA
		end
	end
	-- light from the north-west
	local dx = Ground.hOriginal(x + 12, z) - h
	local dz = Ground.hOriginal(x, z + 12) - h
	local shade = math.clamp(1 - (dx + dz) * 0.035, 0.6, 1.3)
	return Color3.new(math.clamp(col.R * shade, 0, 1), math.clamp(col.G * shade, 0, 1), math.clamp(col.B * shade, 0, 1))
end
local function drawPicture(layer)
	local pixels = buffer.create(RES * RES * 4)
	local t0 = os.clock()
	for j = 0, RES - 1 do
		local z = -EXTENT + (j + 0.5) / RES * EXTENT * 2
		for i = 0, RES - 1 do
			local x = -EXTENT + (i + 0.5) / RES * EXTENT * 2
			local c = colourAt(x, z, layer)
			local o = (j * RES + i) * 4
			buffer.writeu8(pixels, o, math.floor(c.R * 255))
			buffer.writeu8(pixels, o + 1, math.floor(c.G * 255))
			buffer.writeu8(pixels, o + 2, math.floor(c.B * 255))
			buffer.writeu8(pixels, o + 3, 255)
		end
		if os.clock() - t0 > 0.005 then
			task.wait()
			t0 = os.clock()
		end
	end
	return pixels
end

function WorldMap.start(HUD)
	local gui = new("ScreenGui", { Name = "WorldMap", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
	local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(11, 20, 16), BorderSizePixel = 0 }, gui)
	local canvas = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true }, bg)
	local world = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) }, canvas)
	local picture = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = MEADOW, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Stretch, ZIndex = 1 }, world)
	local islands=false
	local islandPicture=new("ImageLabel",{Size=UDim2.fromScale(1,1),BackgroundColor3=sea,BorderSizePixel=0,Visible=false,ZIndex=1},world)
	local drawing = new("TextLabel", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0.5, -20), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = 26,
		TextColor3 = C(246, 236, 214), Text = "Drawing the map...", ZIndex = 20 }, bg)
	local header = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(380, 68), BackgroundColor3 = C(12, 34, 45), BackgroundTransparency = 0.09, BorderSizePixel = 0, ZIndex = 19 }, bg)
	new("UICorner", { CornerRadius = UDim.new(0, 13) }, header)
	new("UIStroke", { Color = C(229, 194, 119), Transparency = 0.35 }, header)
	local caption = new("TextLabel", { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 17), BackgroundTransparency = 1, Font = Enum.Font.Fantasy, TextSize = math.clamp(workspace.CurrentCamera.ViewportSize.X / 21, 16, 34), TextColor3 = C(246, 236, 214),
		TextStrokeTransparency = 0.4, Text = "The Realms of Meadowvale", ZIndex = 20 }, bg)
	local where = new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 50), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, TextSize = 18, TextColor3 = C(232, 222, 200),
		TextStrokeTransparency = 0.5, Text = "", ZIndex = 20 }, bg)
	local legend = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.new(1, 0, 0, 38), Position = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = C(12, 34, 45), BackgroundTransparency = 0.12, BorderSizePixel = 0, Font = Enum.Font.Merriweather, TextSize = 15,
		TextColor3 = C(232, 222, 200), TextStrokeTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Center,
		Text = "◆  Blue to travel, grey to track     ◎  Portal     ✦  Shrine     ▲  Camp     ▪  Treasure", TextWrapped = true, ZIndex = 20 }, bg)
	local close = new("TextButton", { Modal = true, Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -60, 0, 16), BackgroundColor3 = C(40, 32, 26), Text = "X", Font = Enum.Font.GothamBold,
		TextSize = 20, TextColor3 = C(246, 236, 214), ZIndex = 20 }, bg)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, close)

	-- the picture, drawn in the background the first time the game starts
	local function paint(surface,layer)
		local ok,pixels = pcall(drawPicture,layer)
		if not ok then
			drawing.Text = ""
			return
		end
		local okImg, img = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(RES, RES) })
		end)
		if okImg and img then
			local wrote = pcall(function()
				img:WritePixelsBuffer(Vector2.zero, Vector2.new(RES, RES), pixels)
				surface.ImageContent = Content.fromObject(img)
			end)
			if wrote then
				drawing.Text = ""
				return
			end
		end
		-- no EditableImage here: a coarser map made of squares
		local N = 32
		for j = 0, N - 1 do
			for i = 0, N - 1 do
				local x, z = -EXTENT + (i + 0.5) / N * EXTENT * 2, -EXTENT + (j + 0.5) / N * EXTENT * 2
				new("Frame", { Size = UDim2.fromScale(1 / N + 0.001, 1 / N + 0.001), Position = UDim2.fromScale(i / N, j / N), BorderSizePixel = 0, BackgroundColor3 = colourAt(x, z, layer), ZIndex = 1 }, surface)
			end
			task.wait()
		end
		drawing.Text = ""
	end
	task.spawn(function()
		paint(picture,false)
		paint(islandPicture,true)
	end)
	local function inIsles(pos)
		return (Ground.realmAt(pos.X,pos.Z) or 1)>1
	end
	local symbols={}
	-- markers, placed by world position (0..1 across the map)
	-- the map shows every realm where it once lay, so places in a realm are drawn at their old spot
	local function at(pos)
		local x, z = Ground.toOriginal(pos.X, pos.Z)
		return UDim2.fromScale((x + EXTENT) / (EXTENT * 2), (z + EXTENT) / (EXTENT * 2))
	end
	local labels = {}
	local viewMessage, messageUntil = "", 0
	local function label(pos, text, opts)
		local l = new("TextLabel", { Position = at(pos), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(240, opts.big and 30 or 18), BackgroundTransparency = 1,
			Font = opts.big and Enum.Font.Fantasy or Enum.Font.GothamBold, TextSize = opts.big and 22 or 13, TextColor3 = opts.color or C(255, 231, 176),
			TextTransparency = opts.big and 0.15 or 0, TextStrokeTransparency = 0.35, Text = string.upper(text), ZIndex = opts.big and 3 or 6 }, world)
		local screen = at(pos)
		labels[#labels + 1] = { l = l, island=opts.island or inIsles(pos), minZoom = opts.minZoom or 0, big = opts.big,
			x = screen.X.Scale - 0.5, y = screen.Y.Scale - 0.5,
			half = (utf8.len(l.Text) or #l.Text) * (opts.big and 6.75 or 4.45) + 5 }
		return l
	end
	local function icon(pos, glyph, color, size, text, minZoom, reveal)
		local i = new("TextLabel", { Position = at(pos), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
			TextSize = size, TextColor3 = color, TextStrokeTransparency = 0.2, Text = glyph, ZIndex = 5 }, world)
		table.insert(symbols,{image=i,island=inIsles(pos),reveal=reveal or 1.8})
		if text then
			local l = label(pos, text, { minZoom = minZoom or 3.6 })
			l.Position = at(pos) + UDim2.fromOffset(0, size)
			i.MouseEnter:Connect(function()
				viewMessage, messageUntil = text, os.clock() + 2
			end)
		end
		return i
	end
	for _, b in ipairs(W.biomes) do
		label(b.center, b.name, { island=true,big = true, color = C(255, 255, 255), minZoom = 1.45 })
	end
	for _,z in ipairs(Atlas.zones) do
		local l=label(z.center,z[1],{big=true,color=C(255,247,220),minZoom=1})
		l.Position=at(z.center)+UDim2.fromOffset(0,-23)
	end
	for _,s in ipairs(Atlas.sites) do
		if s.vault then
			icon(s.pos,"⚔",C(255,156,91),19,require(Shared.Vaults)[s.vault][1],3,1.3)
		elseif s.kind=="Camp" then
			icon(s.pos,"▲",C(255,100,85),14,s.name.." · Lv "..s.level,4,2)
		elseif s.kind=="Seal" then
			icon(s.pos,"✦",C(255,218,126),19,s.name,3.5,2)
		elseif s.kind~="Village" and s.kind~="Portal" then
			icon(s.pos,"▪",C(255,238,183),15,s.name,5.5,2.5)
		end
	end
	icon(require(Shared.StarRules).Altar, "✦", C(108, 253, 242), 20, "Starfall · Lv 3", 2.6)
	for _, v in ipairs(W.villages) do
		icon(v.pos, "■", C(255, 214, 120), 14, v.name)
	end
	for _, c in ipairs(W.camps) do
		icon(c.pos, "▲", C(224, 71, 58), 13, c.name .. " · Lv " .. c.level .. "–" .. (c.level + Config.LeaderBonus))
	end
	for _, g in ipairs(Config.Guardians) do
		icon(g.pos, "★", C(255, 138, 58), 18, g.name .. " · Lv " .. g.level, 2.6)
	end
	for ri = 2, #Ground.realms do
		local r = Ground.realms[ri]
		if r.portal then
			icon(Vector3.new(r.portal.X, 0, r.portal.Z), "◎", C(200, 160, 255), 22, r.name, 1.5,0)
			icon(r.arrive,"◎",C(210,172,255),20,"Return to Meadowvale",2,0)
		end
	end
	-- the ruins and the great foes' arenas (the server says where it raised them)
	task.spawn(function()
		local raw = ReplicatedStorage:GetAttribute("Ruins")
		while not raw do
			task.wait(1)
			raw = ReplicatedStorage:GetAttribute("Ruins")
		end
		local ok, list = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		if ok and type(list) == "table" then
			for _, r in ipairs(list) do
				local pos = Vector3.new(r[2], 0, r[3])
				if r[4] == "arena" then
					icon(pos, "☠", C(255, 90, 70), 20, r[1])
				else
					icon(pos, "♜", C(200, 190, 170), 13, r[1], 5)
				end
			end
		end
	end)
	local P = Config.Places
	icon(Config.Practice, "▲", C(139, 239, 160), 14, "Lantern Glade · Lv 2", 5)
	for _, l in ipairs({ { P.tower, "Old Tower" }, { P.hollow, "Hollow King · Lv " .. Config.KingLevel }, { P.lake, "Mirror Lake" }, { P.stones, "Standing Stones" }, { P.rift, "The Rift" }, { P.start, "Start" } }) do
		icon(l[1], "●", C(246, 240, 223), 10, l[2], l[2] == "Start" and 9 or 5)
	end
	for i, w in ipairs(Config.Guardians) do
		if w.ward then
			icon(P.wards[w.ward], "◇", C(255, 214, 140), 14, "Ward stone")
		end
	end
	local ways = {}
	for i, w in ipairs(W.ways) do
		local b = new("TextButton", { Position = at(w.pos), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(33, 33), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
			TextSize = 20, TextColor3 = C(122, 122, 128), TextStrokeTransparency = 0.2, Text = "◆", ZIndex = 7 }, world)
		ways[i] = b
		b.Name="Travel"..i
		local name=label(w.pos,w.name,{minZoom=2.9,color=C(202,239,255)})
		name.Position=at(w.pos)+UDim2.fromOffset(0,18)
		b.Activated:Connect(function()
			local mask = player:GetAttribute("Ways") or 0
			if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then
				WorldMap.close()
				ReplicatedStorage.Remotes.Travel:FireServer(i)
			else
				Weather.setWaypoint(Ground.at(w.pos),w.name)
				WorldMap.close()
				HUD.message("Rest at " .. w.name .. " to unlock travel.",C(173,218,255))
			end
		end)
	end
	local target = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(21, 21), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 21,
		TextColor3 = C(255, 213, 112), TextStrokeTransparency = 0, Text = "◇", ZIndex = 8 }, world)
	local me = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 26,
		TextColor3 = C(255, 255, 255), TextStrokeTransparency = 0, Text = "▲", ZIndex = 9 }, world)

	-- zoom and pan
	local view = { x = 0, z = 0, zoom = 1 }
	local function fit()
		local vs = canvas.AbsoluteSize
		return math.min(vs.X, vs.Y) * 0.95
	end
	local layerButton, clearButton
	local function apply()
		picture.Visible=not islands
		islandPicture.Visible=islands
		caption.Text=islands and "The Six Dimensions" or "Meadowvale"
		if layerButton then layerButton.Text=islands and "Main" or "Isles" end
		for _,m in ipairs(symbols) do m.image.Visible=m.island==islands and view.zoom>=m.reveal end
		for i,b in ipairs(ways) do b.Visible=inIsles(W.ways[i].pos)==islands end
		local size = fit() * view.zoom
		world.Size = UDim2.fromOffset(size, size)
		world.Position = UDim2.new(0.5, -view.x / (EXTENT * 2) * size, 0.5, -view.z / (EXTENT * 2) * size)
		local vs = canvas.AbsoluteSize
		local small = vs.X < 680
		local top = small and 57 or 14
		header.Size = UDim2.fromOffset(math.min(vs.X - 20, 418), 64)
		header.Position = UDim2.new(0.5, 0, 0, top)
		caption.TextSize = small and 19 or 26
		caption.Position = UDim2.fromOffset(0, top + 1)
		where.Position = UDim2.fromOffset(0, top + 34)
		where.TextSize = small and 12 or 16
		legend.TextSize = small and 12 or 15
		local occupied = {}
		local function room(x, y, half, height)
			if x < half or x > vs.X - half or y < height or y > vs.Y - 40 - height then return false end
			if math.abs(x - vs.X / 2) < header.Size.X.Offset / 2 + half and y < top + 70 + height then return false end
			if x + half > vs.X - 72 and (math.abs(y - vs.Y / 2) < 82 or y < 65) then return false end
			if x - half < 180 and y < 62 then return false end
			for _, r in ipairs(occupied) do
				if math.abs(x - r.x) < half + r.w and math.abs(y - r.y) < height + r.h then return false end
			end
			occupied[#occupied + 1] = {x = x, y = y, w = half, h = height}
			return true
		end
		-- Use physical pixels for separation so zooming in reveals individual sites.
		for _, l in ipairs(labels) do
			local x = vs.X / 2 + (l.x - view.x / (2 * EXTENT)) * size
			local y = vs.Y / 2 + (l.y - view.z / (2 * EXTENT)) * size + l.l.Position.Y.Offset
			l.l.Visible = l.island==islands and view.zoom >= l.minZoom and (not l.big or view.zoom < 3.8)
				and room(x, y, l.half, l.big and 16 or 10)
		end
	end
	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
	local function control(text, y, callback, left)
		local b = new("TextButton", { AnchorPoint = Vector2.new(left and 0 or 1, 0.5), Position = UDim2.new(left and 0 or 1, left and 14 or -16, 0.5, y), Size = UDim2.fromOffset(left and 60 or 48, 44),
			BackgroundColor3 = C(20, 40, 50), Font = Enum.Font.GothamBold, Text = text, TextSize = #text > 3 and 13 or 22, TextColor3 = C(255, 227, 160), ZIndex = 20 }, bg)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
		b.Activated:Connect(callback)
		return b
	end
	control("+", -54, function()
		view.zoom = math.min(14, view.zoom * 1.4)
		apply()
	end)
	control("–", 0, function()
		view.zoom = math.max(0.8, view.zoom / 1.4)
		apply()
	end)
	control("Me", 54, function()
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if r then
			islands=inIsles(r.Position)
			view.x, view.z = Ground.toOriginal(r.Position.X, r.Position.Z)
			view.zoom = 6
			apply()
		end
	end)
	layerButton=control("Isles",0,function()
		islands=not islands
		view.x,view.z,view.zoom=0,0,1
		apply()
	end,true)
	clearButton=control("Unpin",54,function()
		Weather.clearWaypoint()
		clearButton.Visible=false
	end,true)
	local panel=new("Frame",{Name="GateRoutes",AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(414,360),
		BackgroundColor3=sea,BorderSizePixel=0,Visible=false,ZIndex=24},bg)
	panel.Active=true
	new("UICorner",{CornerRadius=UDim.new(0,14)},panel)
	new("UIStroke",{Color=C(233,192,111)},panel)
	local heading=new("TextButton",{Size=UDim2.new(1,0,0,38),Text="Choose a route                            ×",Font=Enum.Font.GothamBold,TextSize=16,
		TextColor3=C(255,222,152),BackgroundTransparency=1,ZIndex=25},panel)
	heading.Activated:Connect(function() panel.Visible=false end)
	local routes={}
	for i=2,7 do
		local g=Atlas.gates[i]
		local row=new("TextButton",{Name="Track"..g.name,Position=UDim2.new(0,8,(i-2)/6,38-(i-2)*7),Size=UDim2.new(1,-16,1/6,-10),
			BackgroundColor3=C(33,59,76),TextColor3=C(250,236,202),TextWrapped=true,TextSize=14,Font=Enum.Font.GothamBold,ZIndex=25},panel)
		new("UICorner",{CornerRadius=UDim.new(0,8)},row)
		routes[i]=row
		row.Activated:Connect(function()
			local open=Atlas.open(player,i)
			Weather.setWaypoint(Ground.at(open and g.pos or g.seal.pos),open and W.realms[i].name or g.seal.name)
			WorldMap.close()
			HUD.message(Atlas.hint(player,i),C(255,223,153))
		end)
	end
	control("Gates",-54,function()
		local vs=workspace.CurrentCamera.ViewportSize
		panel.Size=UDim2.fromOffset(math.min(vs.X-20,470),math.min(vs.Y-12,400))
		for i,row in pairs(routes) do
			local g=Atlas.gates[i]
			local open=Atlas.open(player,i)
			row.TextSize=(vs.X<400 or vs.Y<365) and 11 or 14
			row.TextColor3=open and C(149,245,207) or C(252,229,181)
			row.Text=W.realms[i].name.."  ·  "..(open and "Open" or Atlas.zones[g.zone][2]).."  ·  Lv "..W.realms[i].unlock.." suggested\n"..Atlas.hint(player,i)
		end
		panel.Visible=not panel.Visible
	end,true)
	local dragging, last = false, nil
	canvas.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, last = true, input.Position
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not WorldMap.open or panel.Visible then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			view.zoom = math.clamp(view.zoom * (input.Position.Z > 0 and 1.25 or 0.8), 0.8, 14)
			apply()
		elseif dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) and last then
			local d = input.Position - last
			last = input.Position
			local size = fit() * view.zoom
			view.x = math.clamp(view.x - d.X / size * EXTENT * 2, -EXTENT, EXTENT)
			view.z = math.clamp(view.z - d.Y / size * EXTENT * 2, -EXTENT, EXTENT)
			apply()
		end
	end)
	close.Activated:Connect(function()
		WorldMap.close()
	end)

	local conn
	function WorldMap.openMap()
		if WorldMap.open then
			return
		end
		WorldMap.open = true
		gui.Enabled = true
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		islands=root~=nil and inIsles(root.Position)
		view.x,view.z,view.zoom=0,0,1
		panel.Visible=false
		clearButton.Visible=Weather.waypoint~=nil
		apply()
		conn = RunService.RenderStepped:Connect(function()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			local c = player.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r then
				me.Visible=inIsles(r.Position)==islands
				me.Position = at(r.Position)
				local _, realm = Ground.realmAt(r.Position.X, r.Position.Z)
				where.Text = os.clock() < messageUntil and viewMessage or (realm and realm.name or "The void")
				target.Visible = Guide.target ~= nil and inIsles(Guide.target)==islands
				if Guide.target then target.Position = at(Guide.target) end
				local look = workspace.CurrentCamera.CFrame.LookVector
				me.Rotation = math.deg(math.atan2(look.X, -look.Z))
			end
			local mask = player:GetAttribute("Ways") or 0
			for i, b in ipairs(ways) do
				b.TextColor3 = math.floor(mask / 2 ^ (i - 1)) % 2 == 1 and C(106, 180, 255) or C(122, 122, 128)
			end
		end)
	end
	function WorldMap.close()
		if not WorldMap.open then
			return
		end
		WorldMap.open = false
		gui.Enabled = false
		if conn then
			conn:Disconnect()
			conn = nil
		end
		UserInputService.MouseIconEnabled = false
	end
	function WorldMap.toggle()
		if WorldMap.open then
			WorldMap.close()
		else
			WorldMap.openMap()
		end
	end
end

return WorldMap
