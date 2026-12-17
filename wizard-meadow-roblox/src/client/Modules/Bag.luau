-- Your bag (B, or the bag button): everything you are carrying, as tiles in a leather satchel,
-- sorted into potions, reagents, runes and the rest, with your gold at the top. Point at a tile
-- to read what it is; click a potion to drink it.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))

local Bag = { open = false }
function Bag.refresh() end
function Bag.close() end
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PARCH, INK, LEATHER, EDGE, GOLD = C(242, 230, 202), C(42, 26, 12), C(92, 58, 34), C(52, 32, 18), C(235, 196, 110)
local TITLE, BODY = Enum.Font.Fantasy, Enum.Font.Merriweather

local TABS = { { "All", nil }, { "Potions", "potion" }, { "Reagents", "reagent" }, { "Runes", "rune" }, { "Other", "other" } }
local function kindOf(id)
	if id == "potion" or id == "bigpotion" then
		return "potion"
	end
	if string.sub(id, 1, 1) == "r" and Book.Schools[string.sub(id, 2)] then
		return "rune"
	end
	for _, list in pairs(Book.Reagents) do
		if table.find(list, id) then
			return "reagent"
		end
	end
	return "other"
end
local ORDER = { potion = 1, reagent = 2, rune = 3, other = 4 }

function Bag.start(HUD, getBook, remotes)
	local new = HUD.new
	local shade = new("TextButton", { Name = "BagShade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false,
		Modal = true, Visible = false, ZIndex = 40 }, HUD.gui)
	local win = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 470), BackgroundColor3 = LEATHER, BorderSizePixel = 0, ZIndex = 41 }, shade)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, win)
	new("UIStroke", { Color = EDGE, Thickness = 4 }, win)
	new("UIGradient", { Color = ColorSequence.new(C(120, 78, 46), C(78, 48, 28)), Rotation = 90 }, win)
	local scale = new("UIScale", {}, win)
	-- stitching round the edge
	local stitch = new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20), BackgroundTransparency = 1, ZIndex = 41 }, win)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, stitch)
	new("UIStroke", { Color = C(214, 170, 110), Thickness = 1.5, Transparency = 0.35, LineJoinMode = Enum.LineJoinMode.Round }, stitch)
	new("TextLabel", { Position = UDim2.fromOffset(24, 18), Size = UDim2.fromOffset(300, 36), BackgroundTransparency = 1, Font = TITLE, TextSize = 32, TextColor3 = PARCH, TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5, Text = "Your Bag", ZIndex = 42 }, win)
	local gold = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -70, 0, 22), Size = UDim2.fromOffset(200, 30), BackgroundTransparency = 1, Font = TITLE, TextSize = 24, TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.5, Text = "0 gold", ZIndex = 42 }, win)
	local close = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C(150, 44, 30), Font = Enum.Font.GothamBold,
		TextSize = 18, TextColor3 = PARCH, Text = "X", ZIndex = 43 }, win)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, close)
	local starRules = require(ReplicatedStorage.Shared.StarRules)
	local wings = new("TextButton", { Name = "Starfall", Position = UDim2.fromOffset(170, 19), Size = UDim2.fromOffset(195, 36),
		BackgroundColor3 = C(19, 46, 62), BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = PARCH, Text = "", ZIndex = 44 }, win)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, wings)
	local function status()
		local wins = player:GetAttribute("StarWins") or 0
		local _, title, tint = starRules.style(player)
		wings.TextColor3 = tint
		wings.Text = wins < 1 and "✦  Wings   ·   Starfall" or ("✦  " .. title .. (player:GetAttribute("HideStars") and "   /   Off" or "   /   On"))
	end
	status()
	player:GetAttributeChangedSignal("StarWins"):Connect(status)
	player:GetAttributeChangedSignal("HideStars"):Connect(status)
	player:GetAttributeChangedSignal("StarStyle"):Connect(status)
	-- the tabs
	local tabRow = new("Frame", { Position = UDim2.fromOffset(24, 64), Size = UDim2.new(1, -48, 0, 32), BackgroundTransparency = 1, ZIndex = 42 }, win)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabRow)
	local tabButtons, current = {}, nil
	-- the tiles
	local grid = new("ScrollingFrame", { Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 1, -184), BackgroundColor3 = C(52, 32, 18), BackgroundTransparency = 0.3, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollBarImageColor3 = GOLD, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 42 }, win)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, grid)
	new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, grid)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(100, 104), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	-- what the tile under the mouse is
	local info = new("TextLabel", { Position = UDim2.new(0, 24, 1, -72), Size = UDim2.new(1, -48, 0, 52), BackgroundColor3 = PARCH, Font = BODY, TextSize = 15, TextColor3 = INK, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "  Point at something to see what it is.", ZIndex = 42 }, win)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, info)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, info)

	local gallery = new("Frame", { Name = "WingGallery", Position = grid.Position, Size = grid.Size, Visible = false,
		BackgroundTransparency = 1, ZIndex = 45 }, win)
	local cards = {}
	local function viewStatus()
		if not gallery.Visible then return end
		local wins = player:GetAttribute("StarWins") or 0
		local worn = player:GetAttribute("HideStars") and 0 or starRules.style(player)
		info.Text = wins == 0 and "Find the star south of Lantern Glade at level 3. Defeat Aster inside the ring to earn wings." or
			("Wins  " .. wins .. "     /     Best  " .. starRules.bestText(player:GetAttribute("StarBest")) .. "     /     Select a pair to wear or hide.")
		for index, card in ipairs(cards) do
			local need = starRules.Milestones[index]
			local ready = wins >= need
			card.Text = ready and (worn == index and "Wearing  ·  Hide" or "Wear") or (need == 1 and "Win once" or need .. " wins")
			card.TextColor3 = ready and INK or PARCH
			card.BackgroundColor3 = ready and GOLD or C(55, 69, 86)
		end
	end
	local function showGallery(visible)
		grid.Visible, gallery.Visible = not visible, visible
		if not visible then
			info.Text = "Select an item to inspect it or a potion to drink it."
			return
		end
		if #cards == 0 then
			local Star = require(script.Parent.Starlight)
			for i, need in ipairs(starRules.Milestones) do
				local tier, title, tint = starRules.tier(need)
				local card = new("Frame", { Position = UDim2.fromOffset((i-1)*194,0), Size = UDim2.fromOffset(184,286), BackgroundColor3 = C(12,30,49), BorderSizePixel = 0 }, gallery)
				new("UICorner", { CornerRadius = UDim.new(0,11) }, card)
				new("UIStroke", { Color = tint, Thickness = 1.5 }, card)
				new("TextLabel", { Position = UDim2.fromOffset(0,17), Size = UDim2.fromOffset(184,32), Text = title, TextColor3 = tint, Font = TITLE, TextSize = 24, BackgroundTransparency = 1 }, card)
				local viewport = new("ViewportFrame", { Position = UDim2.fromOffset(4,48), Size = UDim2.fromOffset(176,166), BackgroundTransparency = 1, Ambient = C(215,228,245) }, card)
				Star.preview(viewport, tier, tint)
				local wear = new("TextButton", { Name = title, Position = UDim2.fromOffset(14,222), Size = UDim2.fromOffset(156,43), Font = Enum.Font.GothamBold, TextSize = 15, BorderSizePixel = 0 }, card)
				new("UICorner", { CornerRadius = UDim.new(0,8) }, wear)
				cards[i] = wear
				wear.Activated:Connect(function()
					if (player:GetAttribute("StarWins") or 0) < need then return end
					if starRules.style(player) == i and not player:GetAttribute("HideStars") then
						ReplicatedStorage.Remotes.Act:FireServer("stars")
					else
						ReplicatedStorage.Remotes.Act:FireServer("stars", i)
					end
				end)
			end
		end
		viewStatus()
	end
	for _, attribute in ipairs({"HideStars","StarStyle","StarWins","StarBest"}) do
		player:GetAttributeChangedSignal(attribute):Connect(viewStatus)
	end
	wings.Activated:Connect(function() showGallery(not gallery.Visible) end)
	local function describe(id, it, n)
		local kind = kindOf(id)
		if it and it.vault then return it.name.."  ×"..n.."  ·  Rare relic from "..it.vault..". First find grants a skill point." end
		local what = kind == "potion" and "Click to drink it." or kind == "reagent" and "A reagent. Spells need these to study and to rank up." or kind == "rune" and "A rune. The strongest spells of its school need one." or "Used for studying and ranking up spells."
		return (it and it.name or id) .. "  ×" .. n .. "   ·   " .. what
	end

	local function refresh()
		for _, c in ipairs(grid:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local st = getBook()
		local ls = player:FindFirstChild("leaderstats")
		gold.Text = (ls and ls:FindFirstChild("Gold") and ls.Gold.Value or 0) .. " gold"
		local list = {}
		for id, n in pairs(st and st.inv or {}) do
			if type(n) == "number" and n > 0 then
				table.insert(list, { id = id, n = n, kind = kindOf(id), it = Book.Items[id] })
			end
		end
		table.sort(list, function(a, b)
			if ORDER[a.kind] ~= ORDER[b.kind] then
				return ORDER[a.kind] < ORDER[b.kind]
			end
			return (a.it and a.it.name or a.id) < (b.it and b.it.name or b.id)
		end)
		local shown = 0
		for i, e in ipairs(list) do
			if not current or e.kind == current then
				shown = shown + 1
				local color = e.it and e.it.color or C(200, 200, 200)
				local tile = new("TextButton", { LayoutOrder = i, BackgroundColor3 = C(70, 44, 26), AutoButtonColor = true, Text = "", ZIndex = 43 }, grid)
				new("UICorner", { CornerRadius = UDim.new(0, 8) }, tile)
				new("UIStroke", { Color = color:Lerp(C(0, 0, 0), 0.3), Thickness = 2 }, tile)
				-- a gem for reagents, a bottle for potions, a stone for runes
				local gem = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 38), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = color, BorderSizePixel = 0,
					Rotation = e.kind == "reagent" and 45 or 0, ZIndex = 44 }, tile)
				new("UICorner", { CornerRadius = UDim.new(e.kind == "potion" and 1 or 0, e.kind == "potion" and 0 or (e.kind == "rune" and 10 or 6)) }, gem)
				new("UIGradient", { Color = ColorSequence.new(color:Lerp(C(255, 255, 255), 0.55), color:Lerp(C(0, 0, 0), 0.25)), Rotation = 120 }, gem)
				new("UIStroke", { Color = C(20, 12, 6), Thickness = 1.5, Transparency = 0.3 }, gem)
				if e.kind == "rune" then
					new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = TITLE, TextSize = 20, TextColor3 = C(30, 20, 10), Text = string.upper(string.sub(e.id, 2, 2)), ZIndex = 45 }, gem)
				end
				new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(40, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 15,
					TextColor3 = PARCH, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Right, Text = "×" .. e.n, ZIndex = 45 }, tile)
				new("TextLabel", { Position = UDim2.new(0, 4, 1, -36), Size = UDim2.new(1, -8, 0, 32), BackgroundTransparency = 1, Font = BODY, TextSize = 12, TextColor3 = PARCH, TextWrapped = true,
					Text = e.it and e.it.name or e.id, ZIndex = 45 }, tile)
				tile.MouseEnter:Connect(function()
					info.Text = describe(e.id, e.it, e.n)
				end)
				tile.Activated:Connect(function()
					if e.kind == "potion" then
						remotes.UsePotion:FireServer(e.id)
						task.delay(0.3, refresh)
					else
						info.Text = describe(e.id, e.it, e.n)
					end
				end)
			end
		end
		if shown == 0 then
			new("TextLabel", { LayoutOrder = 0, BackgroundTransparency = 1, Font = BODY, TextSize = 14, TextColor3 = PARCH, TextWrapped = true, Text = "Nothing here yet.", ZIndex = 43 }, grid)
		end
		for k, b in pairs(tabButtons) do
			b.BackgroundColor3 = (TABS[k][2] == current) and C(150, 44, 30) or C(60, 38, 22)
		end
	end
	for k, t in ipairs(TABS) do
		local b = new("TextButton", { Size = UDim2.fromOffset(100, 30), BackgroundColor3 = C(60, 38, 22), Font = TITLE, TextSize = 16, TextColor3 = PARCH, Text = t[1], ZIndex = 43 }, tabRow)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
		tabButtons[k] = b
		b.Activated:Connect(function()
			current = t[2]
			showGallery(false)
			refresh()
		end)
	end

	local zoom
	local function fit(animate)
		local vs = workspace.CurrentCamera.ViewportSize
		local target = math.clamp(math.min((vs.X - 30) / 620, (vs.Y - 35) / 470), 0.34, 1.15)
		if zoom then zoom:Cancel() end
		if animate then
			scale.Scale = 0.85 * target
			zoom = TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target })
			zoom:Play()
		else
			scale.Scale = target
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if Bag.open then fit(false) end
	end)
	function Bag.toggle()
		Bag.open = not Bag.open
		shade.Visible = Bag.open
		if Bag.open then
			showGallery(false)
			refresh()
			fit(true)
		end
	end
	function Bag.close()
		if Bag.open then
			Bag.toggle()
		end
	end
	Bag.refresh = function()
		if Bag.open then
			refresh()
		end
	end
	close.Activated:Connect(Bag.close)
	shade.Activated:Connect(function()
		-- a click outside the bag closes it
		local m = game:GetService("UserInputService"):GetMouseLocation()
		local p, s = win.AbsolutePosition, win.AbsoluteSize
		if m.X < p.X or m.X > p.X + s.X or m.Y < p.Y or m.Y > p.Y + s.Y then
			Bag.close()
		end
	end)
end

return Bag
