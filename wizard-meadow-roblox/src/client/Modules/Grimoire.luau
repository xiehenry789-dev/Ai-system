-- The Grimoire of Meadowvale, as in the original: a leather-bound book of 124 pages that turn.
-- Endpaper, title, contents, "On Learning Spells", then for each of the ten schools a chapter
-- page, its ten spells (with Study, Rank up and Equip) and a page of field notes.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Spellbook"))
local Content = require(ReplicatedStorage.Shared:WaitForChild("Content"))

-- the spells' pages, then the Journal (one page per note of the hidden story) and the Achievements
local PAGES = {}
for _, p in ipairs(Book.Pages) do
	PAGES[#PAGES + 1] = p
end
local JOURNAL_PAGE = #PAGES + 1
PAGES[#PAGES + 1] = { kind = "journal" }
for i, note in ipairs(Content.Lore) do
	PAGES[#PAGES + 1] = { kind = "note", note = note, n = i }
end
local ACH_PAGE = #PAGES + 1
for first = 1, #Content.Achievements, 11 do
	PAGES[#PAGES + 1] = { kind = "achievements", from = first }
end

local G = { open = false, state = nil, at = 1 }
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PAPER, PAPER2, INK, FADED, RED, GOLD, LEATHER = C(246, 236, 210), C(232, 216, 180), C(44, 28, 14), C(120, 96, 70), C(150, 44, 30), C(196, 150, 70), C(78, 42, 26)
local BODY, TITLE = Enum.Font.Merriweather, Enum.Font.Fantasy

local HUD, action
local root, pages, navLabel, prevB, nextB
local pw, ph, fs, single = 300, 430, 13, false

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function txt(parent, text, size, props)
	props = props or {}
	local t = new("TextLabel", {
		BackgroundTransparency = 1, Text = text, Font = props.Font or BODY, TextSize = size, TextColor3 = props.Color or INK,
		TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, size + 4),
		TextXAlignment = props.Align or Enum.TextXAlignment.Left, LayoutOrder = props.Order or 0, RichText = props.Rich or false,
	}, parent)
	return t
end

local function rule(parent, color, order)
	local r = new("Frame", { Size = UDim2.new(0.5, 0, 0, 2), BackgroundColor3 = color or GOLD, BorderSizePixel = 0, LayoutOrder = order or 0 }, parent)
	return r
end

local function stars(n)
	return string.rep("★", n) .. string.rep("☆", 5 - n)
end

local function known()
	local n = 0
	for i = 1, #Book.Spells do
		if G.state and G.state.rank[i] > 0 then
			n = n + 1
		end
	end
	return n
end

local function knownIn(school)
	local n = 0
	for _, i in ipairs(Book.BySchool[school]) do
		if G.state and G.state.rank[i] > 0 then
			n = n + 1
		end
	end
	return n
end

local function fmtT(s)
	s = math.max(0, math.floor(s + 0.5))
	return s >= 60 and (math.floor(s / 60) .. "m " .. (s % 60) .. "s") or (s .. "s")
end

-- a school's emblem: two turned squares and a glowing centre in its colours
local function emblem(parent, school, size, order)
	local S = Book.Schools[school]
	local holder = new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, LayoutOrder = order or 0 }, parent)
	local a = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), Rotation = 45, BackgroundColor3 = S.ink, BorderSizePixel = 0 }, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, a)
	local b = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = S.color, BorderSizePixel = 0 }, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
	new("UIGradient", { Color = ColorSequence.new(S.color2, S.color), Rotation = 60 }, b)
	new("UIStroke", { Color = GOLD, Thickness = 2 }, a)
	new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Font = TITLE, TextScaled = true, TextColor3 = S.ink, Text = string.sub(S.name, 1, 1) }, holder)
	return holder
end

local function button(parent, text, primary, order, onClick)
	local b = new("TextButton", { Size = UDim2.new(0, 0, 0, fs * 2.2), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = primary and RED or C(92, 64, 40), Font = TITLE, TextSize = fs * 1.15,
		TextColor3 = PAPER, Text = "  " .. text .. "  ", AutoButtonColor = true, LayoutOrder = order or 0 }, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
	b.Activated:Connect(onClick)
	return b
end

local function link(parent, left, right, order, onClick, color)
	local b = new("TextButton", { Size = UDim2.new(1, 0, 0, fs * 1.7), BackgroundTransparency = 1, Text = "", LayoutOrder = order }, parent)
	new("TextLabel", { Size = UDim2.new(0.75, 0, 1, 0), BackgroundTransparency = 1, Font = BODY, TextSize = fs, TextColor3 = color or INK, Text = left, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, b)
	new("TextLabel", { Position = UDim2.fromScale(0.75, 0), Size = UDim2.new(0.25, 0, 1, 0), BackgroundTransparency = 1, Font = BODY, TextSize = fs * 0.95, TextColor3 = FADED, Text = right, TextXAlignment = Enum.TextXAlignment.Right }, b)
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C(210, 190, 150), BorderSizePixel = 0 }, b)
	b.Activated:Connect(onClick)
	return b
end

-- ── one page ──
local function pageFrame(parent)
	local f = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PAPER, BorderSizePixel = 0, ClipsDescendants = true }, parent)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PAPER2), ColorSequenceKeypoint.new(0.08, PAPER), ColorSequenceKeypoint.new(0.92, PAPER), ColorSequenceKeypoint.new(1, PAPER2) }) }, f)
	return f
end

local function body(f, center)
	local b = new("ScrollingFrame", { Position = UDim2.fromScale(0.08, 0.05), Size = UDim2.fromScale(0.84, 0.875), BackgroundTransparency = 1, BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = FADED, ScrollingDirection = Enum.ScrollingDirection.Y }, f)
	new("UIListLayout", { Padding = UDim.new(0, fs * 0.31), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = center and Enum.HorizontalAlignment.Center or Enum.HorizontalAlignment.Left }, b)
	return b
end

local function pageNumber(f, n)
	new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -fs * 0.6), Size = UDim2.fromOffset(60, fs * 1.4), BackgroundTransparency = 1, Font = BODY, TextSize = fs * 0.9, TextColor3 = FADED, Text = tostring(n) }, f)
end

local render = {}

function render.endpaper(f)
	f.BackgroundColor3 = C(128, 74, 44)
	for k = 1, 30 do
		local s = new("Frame", { Position = UDim2.fromScale(math.random(), math.random()), Size = UDim2.fromOffset(math.random(20, 80), math.random(6, 20)), Rotation = math.random(-40, 40), BackgroundColor3 = k % 2 == 0 and C(150, 92, 56) or C(104, 58, 34), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, f)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, s)
	end
	local plate = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.62, 0.22), BackgroundColor3 = PAPER, BorderSizePixel = 0 }, f)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, plate)
	new("UIStroke", { Color = GOLD, Thickness = 3 }, plate)
	local b = body(plate, true)
	b.Position = UDim2.fromScale(0.05, 0.18)
	b.Size = UDim2.fromScale(0.9, 0.7)
	txt(b, "Ex Libris", fs * 1.8, { Font = TITLE, Align = Enum.TextXAlignment.Center, Color = RED, Order = 1 })
	txt(b, "the wizard of Meadowvale", fs, { Align = Enum.TextXAlignment.Center, Color = FADED, Order = 2 })
end

function render.title(f, n)
	local b = body(f, true)
	b.Position = UDim2.fromScale(0.09, 0.12)
	txt(b, "Grimoire\nof Meadowvale", fs * 2.6, { Font = TITLE, Align = Enum.TextXAlignment.Center, Color = INK, Order = 1 })
	txt(b, "being a true account of one hundred spells, in ten schools, and how to learn them", fs, { Align = Enum.TextXAlignment.Center, Color = FADED, Order = 2 })
	emblem(b, "arcane", fs * 7, 3)
	local k = known()
	txt(b, k .. " of 100 spells learned", fs * 1.05, { Align = Enum.TextXAlignment.Center, Order = 4 })
	local bar = new("Frame", { Size = UDim2.new(0.7, 0, 0, 6), BackgroundColor3 = C(210, 190, 150), BorderSizePixel = 0, LayoutOrder = 5 }, b)
	new("Frame", { Size = UDim2.fromScale(k / 100, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, bar)
end

function render.contents(f, n)
	local b = body(f)
	txt(b, "Contents", fs * 2, { Font = TITLE, Color = RED, Order = 1 })
	rule(b, GOLD, 2)
	link(b, "On Learning Spells", "4", 3, function()
		G.goTo(4)
	end)
	for k, school in ipairs(Book.SchoolOrder) do
		local S = Book.Schools[school]
		local kn = knownIn(school)
		link(b, "●  " .. S.name, (kn > 0 and (kn .. "/10   ") or "") .. Book.ChapterPage[school], 3 + k, function()
			G.goTo(Book.ChapterPage[school])
		end, S.ink)
	end
	link(b, "Journal", tostring(JOURNAL_PAGE), 20, function()
		G.goTo(JOURNAL_PAGE)
	end)
	link(b, "Achievements", tostring(ACH_PAGE), 21, function()
		G.goTo(ACH_PAGE)
	end)
	pageNumber(f, n)
end

function render.guide(f, n)
	local b = body(f)
	txt(b, "On Learning Spells", fs * 1.7, { Font = TITLE, Color = RED, Order = 1 })
	rule(b, GOLD, 2)
	local steps = {
		"<b>Gather reagents.</b> Glowing plants grow all over Meadowvale. Walk over one to pick it. The last page of each chapter says where its reagents grow.",
		"<b>Hunt for parts.</b> Monsters drop embers, pelts, fangs and stranger things. Stronger spells need them.",
		"<b>Find runes.</b> Every monster camp you clear leaves a rune behind. Great spells need a rune of their school.",
		"<b>Arcane dust</b> falls from monsters and turns up in drawers.",
		"<b>Study.</b> Once you hold everything a page asks for, press Study. Learning takes a little while as you play.",
		"<b>Rank up.</b> Every level gives a skill point. A point and a few reagents raise a spell one rank, up to ten.",
		"<b>Equip</b> up to five spells. K opens this book; 1 to 5, Q and the wheel switch spells.",
	}
	for k, s in ipairs(steps) do
		txt(b, k .. ".  " .. s, fs * 0.95, { Order = 2 + k, Rich = true })
	end
	pageNumber(f, n)
end

function render.chapter(f, n, p)
	local S = Book.Schools[p.school]
	local b = body(f, true)
	emblem(b, p.school, fs * 5, 1)
	txt(b, S.name, fs * 2.2, { Font = TITLE, Align = Enum.TextXAlignment.Center, Color = S.ink, Order = 2 })
	txt(b, S.sub, fs, { Align = Enum.TextXAlignment.Center, Color = FADED, Order = 3 })
	rule(b, S.color, 4)
	txt(b, S.lore, fs * 0.95, { Align = Enum.TextXAlignment.Center, Color = INK, Order = 5 })
	txt(b, knownIn(p.school) .. " of 10 learned", fs * 0.9, { Align = Enum.TextXAlignment.Center, Color = FADED, Order = 6 })
	for k, i in ipairs(Book.BySchool[p.school]) do
		local s, r = Book.Spells[i], G.state and G.state.rank[i] or 0
		link(b, s.name, r > 0 and string.rep("●", r) or stars(s.tier), 6 + k, function()
			G.goTo(Book.SpellPage[i])
		end, r > 0 and INK or FADED)
	end
	pageNumber(f, n)
end

local picker, meter
local function closePicker()
	if picker then
		picker:Destroy()
		picker = nil
	end
end

local function chooseSlot(i)
	if not root or not G.state then return end
	closePicker()
	local st = G.state
	local from = table.find(st.equip, i)
	local screen = workspace.CurrentCamera.ViewportSize
	picker = new("TextButton", { Name = "SlotPicker", Text = "", AutoButtonColor = false, Modal = true, ZIndex = 10,
		BackgroundColor3 = C(8,18,30), BackgroundTransparency = 0.22, Size = UDim2.fromScale(1,1) }, root)
	local panel = new("Frame", { Size = UDim2.fromOffset(360,344), Position = UDim2.fromScale(0.5,0.5),
		AnchorPoint = Vector2.new(0.5,0.5), BackgroundColor3 = C(17,39,48), BorderSizePixel = 0, Active = true }, picker)
	new("UIScale", { Scale = math.min(1.15, (screen.X - 24)/360, (screen.Y - 22)/344) }, panel)
	new("UIStroke", { Color = GOLD, Thickness = 2 }, panel)
	new("UICorner", { CornerRadius = UDim.new(0,14) }, panel)
	new("TextLabel", { Position = UDim2.fromOffset(17,10), Size = UDim2.fromOffset(326,32), Text = Book.Spells[i].name,
		TextColor3 = PAPER, Font = TITLE, TextSize = 23, BackgroundTransparency = 1 }, panel)
	new("TextLabel", { Position = UDim2.fromOffset(10,41), Size = UDim2.fromOffset(340,18), TextSize = 13,
		Text = from and "Choose a slot to move or swap this spell." or "Choose a slot. Replaced spells stay in your book.",
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextColor3 = C(184,220,223) }, panel)
	for k = 1, 5 do
		local other = Book.Spells[st.equip[k]]
		local current = from == k
		local verb = current and "Remove" or not other and "Equip" or from and "Swap" or "Replace"
		local row = new("TextButton", { Name = "PickSlot" .. k, Text = "", Position = UDim2.fromOffset(14,67+(k-1)*45),
			Size = UDim2.fromOffset(332,40), BorderSizePixel = 0, BackgroundColor3 = current and C(81,62,39) or C(30,60,72) }, panel)
		new("UICorner", { CornerRadius = UDim.new(0,7) }, row)
		new("TextLabel", { Position = UDim2.fromOffset(10,0), Size = UDim2.fromOffset(218,40), BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold, TextColor3 = other and PAPER or C(159,190,192), TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Text = k .. "     " .. (other and other.name or "Empty") }, row)
		new("TextLabel", { Position = UDim2.fromOffset(230,0), Size = UDim2.fromOffset(90,40), Text = verb,
			Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right,
			BackgroundTransparency = 1, TextColor3 = C(255,211,122) }, row)
		row.Activated:Connect(function()
			if not picker then return end
			closePicker()
			if current then action("equip",i) else action("equip",i,k) end
		end)
	end
	local back = new("TextButton", { Name = "CancelSlots", Position = UDim2.fromOffset(14,294), Size = UDim2.fromOffset(332,40),
		BackgroundTransparency = 1, Text = "Back to book", TextSize = 15, Font = Enum.Font.GothamBold, TextColor3 = PAPER }, panel)
	back.Activated:Connect(closePicker)
	picker.Activated:Connect(closePicker)
end

local function updateMeter()
	local s = G.state and G.state.study
	if not meter or not meter.bar.Parent or not s or s.i ~= meter.id then return end
	local elapsed = math.clamp((s.t0 or s.t) + (s.at and os.clock() - s.at or 0), 0, s.dur)
	meter.bar.Size = UDim2.fromScale(elapsed / s.dur,1)
	meter.label.Text = "Studying  ·  " .. fmtT(s.dur - elapsed) .. " left"
end

function render.spell(f, n, p)
	local i = p.spell
	local s = Book.Spells[i]
	local S = Book.Schools[s.school]
	local st = G.state
	local r = st and st.rank[i] or 0
	local studying = st and st.study and st.study.i == i
	local b = body(f)
	-- header: school and tier
	local hd = new("Frame", { Size = UDim2.new(1, 0, 0, fs * 1.4), BackgroundTransparency = 1, LayoutOrder = 1 }, b)
	new("TextLabel", { Size = UDim2.fromScale(0.6, 1), BackgroundTransparency = 1, Font = BODY, TextSize = fs * 0.9, TextColor3 = S.ink, Text = S.name, TextXAlignment = Enum.TextXAlignment.Left }, hd)
	new("TextLabel", { Position = UDim2.fromScale(0.6, 0), Size = UDim2.fromScale(0.4, 1), BackgroundTransparency = 1, Font = BODY, TextSize = fs, TextColor3 = GOLD, Text = stars(s.tier), TextXAlignment = Enum.TextXAlignment.Right }, hd)
	-- art and name
	local art = new("Frame", { Size = UDim2.new(1, 0, 0, fs * 5.2), BackgroundTransparency = 1, LayoutOrder = 2 }, b)
	local e = emblem(art, s.school, fs * 5, 0)
	e.AnchorPoint = Vector2.new(0.5, 0)
	e.Position = UDim2.fromScale(0.5, 0)
	if r == 0 then
		for _, d in ipairs(e:GetDescendants()) do
			if d:IsA("Frame") then
				d.BackgroundTransparency = 0.55
			end
		end
	end
	txt(b, s.name, fs * 1.9, { Font = TITLE, Align = Enum.TextXAlignment.Center, Color = r > 0 and INK or FADED, Order = 3 })
	local Levels = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Levels"))
	local myLevel = player:GetAttribute("Level") or 1
	local needLevel = Levels.rankLevel(i, r)
	txt(b, string.rep("●", r) .. string.rep("○", Levels.MAX_RANK - r) .. "    " .. (r > 0 and ("Rank " .. r .. " of " .. Levels.MAX_RANK) or "Not yet learned"), fs * 0.9, { Align = Enum.TextXAlignment.Center, Color = r > 0 and RED or FADED, Order = 4 })
	if r < Levels.MAX_RANK then
		txt(b, (r == 0 and "Learned at level " or "Next rank at level ") .. needLevel .. (myLevel < needLevel and ("  (you are " .. myLevel .. ")") or ""), fs * 0.85,
			{ Align = Enum.TextXAlignment.Center, Color = myLevel >= needLevel and C(60, 120, 50) or C(170, 60, 40), Order = 4 })
	end
	txt(b, s.desc, fs * 0.98, { Order = 5 })
	txt(b, "<b>" .. S.name .. ".</b> " .. S.effect, fs * 0.9, { Order = 6, Rich = true, Color = S.ink })
	local cd = Book.cooldown(i, math.max(1, r))
	local power = math.floor(Book.power(i, math.max(1, r)) * Levels.power(myLevel) + 0.5)
	txt(b, (s.rune and "Rune circle" or "Cast at once") .. "  ·  " .. (Book.Forms[s.form] or s.form) .. "  ·  Recharge " .. string.format("%.1f", cd) .. "s" .. (power > 0 and ("  ·  Power " .. power) or ""), fs * 0.85, { Order = 7, Color = FADED })
	-- what it costs
	if r < Levels.MAX_RANK and not studying then
		local cost = r > 0 and s.rankCost or s.recipe
		txt(b, r > 0 and ("To reach rank " .. (r + 1)) or "To learn this spell", fs, { Font = TITLE, Order = 8, Color = RED })
		local order = 9
		for id, need in pairs(cost) do
			if need > 0 then
				local have = st and st.inv[id] or 0
				local item = Book.Items[id]
				local row = new("Frame", { Size = UDim2.new(1, 0, 0, fs * 1.35), BackgroundTransparency = 1, LayoutOrder = order }, b)
				local dot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(fs * 0.7, fs * 0.7), BackgroundColor3 = item and item.color or GOLD, BorderSizePixel = 0 }, row)
				new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
				new("TextLabel", { Position = UDim2.new(0, fs * 1.1, 0, 0), Size = UDim2.new(0.7, 0, 1, 0), BackgroundTransparency = 1, Font = BODY, TextSize = fs * 0.92, TextColor3 = INK, Text = need .. " " .. (item and item.name or id), TextXAlignment = Enum.TextXAlignment.Left }, row)
				new("TextLabel", { Position = UDim2.fromScale(0.7, 0), Size = UDim2.fromScale(0.3, 1), BackgroundTransparency = 1, Font = BODY, TextSize = fs * 0.92, TextColor3 = have >= need and C(60, 120, 50) or C(170, 60, 40), Text = math.min(have, 99) .. "/" .. need, TextXAlignment = Enum.TextXAlignment.Right }, row)
				order = order + 1
			end
		end
		if r > 0 then
			local pts = st and st.points or 0
			txt(b, "Skill point   " .. pts .. "/1", fs * 0.92, { Order = order, Color = pts > 0 and C(60, 120, 50) or C(170, 60, 40) })
		end
	end
	-- what you can do
	local acts = new("Frame", { Size = UDim2.new(1, 0, 0, fs * 2.4), BackgroundTransparency = 1, LayoutOrder = 40 }, b)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, fs * 0.6) }, acts)
	if studying then
		local sbar = new("Frame", { Size = UDim2.new(1, 0, 0, fs * 2), BackgroundColor3 = C(210, 190, 150), BorderSizePixel = 0 }, acts)
		meter = { id = i,
			bar = new("Frame", { Size = UDim2.fromScale(0,1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, sbar),
			label = new("TextLabel", { Name = "StudyTime", Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Font = BODY, TextSize = fs*0.9, TextColor3 = INK, Text = "" }, sbar) }
		updateMeter()
	elseif r >= Levels.MAX_RANK then
		txt(acts, "Mastered", fs * 1.2, { Font = TITLE, Color = GOLD })
	elseif myLevel < needLevel then
		txt(acts, "Reach level " .. needLevel, fs * 1.1, { Font = TITLE, Color = FADED })
	else
		button(acts, (r > 0 and "Rank up" or "Study") .. " · " .. fmtT(r > 0 and math.max(8, s.study * 0.35) or s.study), true, 1, function()
			action("study", i)
		end)
	end
	if r > 0 then
		local slot = table.find(st.equip, i)
		local pick = new("TextButton", { Name = "AssignSpell" .. i, Size = UDim2.new(1,-5,0,math.max(38,fs*2.4)),
			BackgroundColor3 = C(24,65,73), TextColor3 = PAPER, Font = Enum.Font.GothamBold, TextSize = math.min(16,fs),
			Text = slot and ("Slot " .. slot .. "   /   Change") or "Choose slot", LayoutOrder = 41, BorderSizePixel = 0 }, b)
		new("UICorner", { CornerRadius = UDim.new(0,6) }, pick)
		pick.Activated:Connect(function() chooseSlot(i) end)
	end
	pageNumber(f, n)
end

function render.notes(f, n, p)
	local S = Book.Schools[p.school]
	local b = body(f)
	txt(b, "Field Notes", fs * 1.8, { Font = TITLE, Color = S.ink, Order = 1 })
	txt(b, "Where to find what " .. S.name .. " asks for", fs * 0.95, { Color = FADED, Order = 2 })
	rule(b, S.color, 3)
	local order = 4
	local function item(id, where)
		local it = Book.Items[id]
		local have = G.state and G.state.inv[id] or 0
		txt(b, "<b>" .. (it and it.name or id) .. "</b>  <font color=\"#7a6046\">(you have " .. have .. ")</font>", fs, { Order = order, Rich = true })
		txt(b, where, fs * 0.88, { Order = order + 1, Color = FADED })
		order = order + 2
	end
	for _, id in ipairs(Book.Reagents[p.school]) do
		item(id, "Grows in " .. (Book.Where[id] or "the meadow") .. ".")
	end
	for _, id in ipairs(Book.Parts[p.school]) do
		item(id, "Dropped by " .. (Book.DroppedBy[id] or "monsters") .. ".")
	end
	item("r" .. p.school, "Left behind when you clear a monster camp, and carried by the Hollow King.")
	item("dust", "Dropped by monsters and found in drawers.")
	pageNumber(f, n)
end

local function found(id)
	return G.state and G.state.lore and table.find(G.state.lore, id) ~= nil
end

function render.journal(f, n)
	local b = body(f)
	txt(b, "Journal", fs * 2, { Font = TITLE, Color = RED, Order = 1 })
	txt(b, "Pieces of an older story, found where they were left.", fs * 0.95, { Color = FADED, Order = 2 })
	rule(b, GOLD, 3)
	for i, note in ipairs(Content.Lore) do
		link(b, found(note.id) and note.title or "· · ·", tostring(JOURNAL_PAGE + i), 3 + i, function()
			G.goTo(JOURNAL_PAGE + i)
		end, found(note.id) and INK or FADED)
	end
	pageNumber(f, n)
end

function render.note(f, n, p)
	local b = body(f)
	local note = p.note
	if found(note.id) then
		txt(b, note.title, fs * 1.6, { Font = TITLE, Color = RED, Order = 1 })
		txt(b, note.by, fs * 0.9, { Color = FADED, Order = 2 })
		rule(b, GOLD, 3)
		for k, line in ipairs(note.text) do
			txt(b, line, fs * 0.95, { Order = 3 + k })
		end
	else
		txt(b, "Not yet found", fs * 1.6, { Font = TITLE, Color = FADED, Order = 1 })
		rule(b, GOLD, 2)
		txt(b, "Look " .. note.hint .. ".", fs, { Order = 3, Color = FADED })
	end
	pageNumber(f, n)
end

function render.achievements(f, n, p)
	local b = body(f)
	if p.from == 1 then
		local got = G.state and G.state.ach and #G.state.ach or 0
		txt(b, "Achievements", fs * 2, { Font = TITLE, Color = RED, Order = 1 })
		txt(b, got .. " of " .. #Content.Achievements, fs * 0.95, { Color = FADED, Order = 2 })
		rule(b, GOLD, 3)
	end
	for i = p.from, math.min(#Content.Achievements, p.from + 10) do
		local a = Content.Achievements[i]
		local have = G.state and G.state.ach and table.find(G.state.ach, a.id) ~= nil
		txt(b, (have and "★  " or "☆  ") .. "<b>" .. a.name .. "</b>  <font color=\"#7a6046\">" .. a.desc .. "</font>", fs * 0.9, { Order = 3 + i, Rich = true, Color = have and INK or FADED })
	end
	pageNumber(f, n)
end

local function fill(frame, n)
	local old = frame:FindFirstChildOfClass("ScrollingFrame")
	local scroll = old and frame:GetAttribute("Page") == n and old.CanvasPosition
	frame:SetAttribute("Page", n)
	for _, c in ipairs(frame:GetChildren()) do
		if not c:IsA("UIGradient") then
			c:Destroy()
		end
	end
	frame.BackgroundColor3 = PAPER
	local p = PAGES[n]
	if p then
		render[p.kind](frame, n, p)
		local page = frame:FindFirstChildOfClass("ScrollingFrame")
		if page and scroll then page.CanvasPosition = scroll end
	end
end

-- ── the spread ──
local function leftOf(at)
	if single then return nil end
	return at * 2 - 1
end
local function rightOf(at)
	return single and at or at * 2
end
local function maxAt()
	return single and #PAGES or math.ceil(#PAGES / 2)
end

local function redraw()
	if not root then
		return
	end
	if not single then
		fill(pages.left, leftOf(G.at))
	end
	fill(pages.right, rightOf(G.at))
	local r = rightOf(G.at)
	navLabel.Text = single and (r .. " / " .. #PAGES) or ("Pages " .. leftOf(G.at) .. "–" .. r .. " of " .. #PAGES)
	prevB.TextTransparency = G.at <= 1 and 0.6 or 0
	nextB.TextTransparency = G.at >= maxAt() and 0.6 or 0
end

-- turning a page: the old page folds into the spine, the new one unfolds from it
local turning = false
function G.turn(to)
	to = math.clamp(to, 1, maxAt())
	if to == G.at or turning or picker then
		return
	end
	turning = true
	local activeRoot = root
	local forward = to > G.at
	local side = forward and pages.right or (single and pages.right or pages.left)
	local leaf = side:Clone()
	leaf.Parent = side.Parent
	leaf.ZIndex = 5
	leaf.AnchorPoint = Vector2.new(forward and 0 or 1, 0)
	leaf.Position = forward and side.Position or (side.Position + UDim2.new(side.Size.X.Scale, side.Size.X.Offset, 0, 0))
	G.at = to
	redraw()
	-- the facing page stays folded until the turning leaf has gone
	local other = forward and (single and pages.right or pages.left) or pages.right
	local size = other.Size
	if other ~= side then
		other.Size = UDim2.new(0, 0, size.Y.Scale, size.Y.Offset)
		if forward then
			other.AnchorPoint = Vector2.new(1, 0)
			other.Position = other.Position + UDim2.new(size.X.Scale, size.X.Offset, 0, 0)
		end
	end
	local tw = TweenService:Create(leaf, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.new(0, 0, side.Size.Y.Scale, side.Size.Y.Offset) })
	tw:Play()
	tw.Completed:Wait()
	if root ~= activeRoot then return end
	leaf:Destroy()
	if other == side then
		other.Size = UDim2.new(0, 0, size.Y.Scale, size.Y.Offset)
	end
	local tw2 = TweenService:Create(other, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size })
	tw2:Play()
	tw2.Completed:Wait()
	if root ~= activeRoot then return end
	other.AnchorPoint = Vector2.new(0, 0)
	other.Position = other == pages.left and UDim2.fromOffset(20, 20) or UDim2.fromOffset(single and 20 or 20 + pw, 20)
	turning = false
end

function G.goTo(page)
	G.turn(single and page or math.ceil(page / 2))
end

local function build()
	local vs = workspace.CurrentCamera.ViewportSize
	single = vs.X < 760 or vs.X < vs.Y * 0.95
	G.at = math.clamp(G.at, 1, maxAt())
	ph = math.max(242, math.floor(math.min(vs.Y - 112, 760)))
	pw = math.floor(ph * 0.7)
	if single then
		pw = math.min(pw, vs.X - 50)
		ph = math.floor(pw / 0.7)
	elseif pw * 2 + 40 > vs.X - 40 then
		pw = math.floor((vs.X - 80) / 2)
		ph = math.floor(pw / 0.7)
	end
	fs = math.max(12, math.floor(pw / 26))
	root = new("Frame", { Name = "Grimoire", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 40 }, HUD.gui)
	local w = (single and pw or pw * 2) + 40
	local cover = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -20), Size = UDim2.fromOffset(w, ph + 40), BackgroundColor3 = LEATHER, BorderSizePixel = 0 }, root)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, cover)
	new("UIStroke", { Color = C(40, 20, 10), Thickness = 3 }, cover)
	new("UIGradient", { Color = ColorSequence.new(C(110, 62, 38), C(64, 32, 18)), Rotation = 90 }, cover)
	local inner = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1 }, cover)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, inner)
	new("UIStroke", { Color = GOLD, Thickness = 1.5, Transparency = 0.3 }, inner)
	pages = {}
	-- each page is a single frame that holds its content directly
	local function makePage(x)
		local f = pageFrame(cover)
		f.Position = UDim2.fromOffset(x, 20)
		f.Size = UDim2.fromOffset(pw, ph)
		return f
	end
	if not single then
		pages.left = makePage(20)
	end
	pages.right = makePage(single and 20 or 20 + pw)
	if not single then
		-- the spine's shadow
		local spine = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(20 + pw, 20), Size = UDim2.fromOffset(24, ph), BackgroundColor3 = C(60, 40, 24), BorderSizePixel = 0, ZIndex = 3 }, cover)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, spine)
	end
	-- the navigation under the book
	local nav = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, ph / 2 + 6), Size = UDim2.fromOffset(math.max(w, 560), 44), BackgroundTransparency = 1 }, root)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, nav)
	local function navButton(text, order, fn, color)
		local b = new("TextButton", { Size = UDim2.fromOffset(text:len() > 2 and 0 or 36, 34), AutomaticSize = text:len() > 2 and Enum.AutomaticSize.X or Enum.AutomaticSize.None, BackgroundColor3 = color or C(52, 34, 22), Font = TITLE, TextSize = 18, TextColor3 = PAPER, Text = text:len() > 2 and ("  " .. text .. "  ") or text, LayoutOrder = order, Modal = true }, nav)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
		b.Activated:Connect(fn)
		return b
	end
	new("UIScale", { Scale = math.min(1, (vs.X - 24) / (single and 444 or 754)) }, nav)
	prevB = navButton("‹", 1, function()
		G.turn(G.at - 1)
	end)
	navLabel = new("TextLabel", { Size = UDim2.fromOffset(150, 34), BackgroundTransparency = 1, Font = BODY, TextSize = 14, TextColor3 = PAPER, TextStrokeTransparency = 0.5, LayoutOrder = 2 }, nav)
	nextB = navButton("›", 3, function()
		G.turn(G.at + 1)
	end)
	navButton("Contents", 4, function()
		G.goTo(3)
	end)
	for k, school in ipairs(single and {} or Book.SchoolOrder) do
		local S = Book.Schools[school]
		local d = new("TextButton", { Size = UDim2.fromOffset(22, 22), BackgroundColor3 = S.color, Text = "", LayoutOrder = 4 + k, AutoButtonColor = true }, nav)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		new("UIStroke", { Color = S.ink, Thickness = 2 }, d)
		d.Activated:Connect(function()
			G.goTo(Book.ChapterPage[school])
		end)
	end
	navButton("Close", 20, function()
		G.close()
	end, RED)
	redraw()
end

function G.openBook(page)
	if G.open then
		return
	end
	G.open = true
	build()
	if page then
		G.at = single and page or math.ceil(page / 2)
		redraw()
	end
	root.BackgroundTransparency = 1
	TweenService:Create(root, TweenInfo.new(0.25), { BackgroundTransparency = 0.45 }):Play()
end

function G.close()
	if not G.open then
		return
	end
	G.open = false
	closePicker()
	meter = nil
	turning = false
	if root then
		root:Destroy()
		root = nil
	end
end

function G.toggle()
	if G.open then
		G.close()
	else
		G.openBook()
	end
end

function G.setState(st)
	G.state = st
	if G.open and not turning then
		redraw()
	end
end

function G.start(hud, doAction)
	HUD = hud
	action = doAction
	G.at = 2
	local revision = 0
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		revision = revision + 1
		local id = revision
		task.delay(0.2, function()
			if id ~= revision or not G.open then return end
			local page = single and G.at or (G.at * 2 - 1)
			G.close()
			G.openBook(page)
		end)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not G.open then
			return
		end
		if picker then
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB then closePicker() end
			return
		end
		if input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
			G.turn(G.at + 1)
		elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
			G.turn(G.at - 1)
		elseif input.KeyCode == Enum.KeyCode.Backspace then
			G.close()
		end
	end)
	-- Keep the scroll position and the button under the player's finger stable.
	local dtTotal = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		if not G.open or not G.state or not G.state.study then return end
		dtTotal = dtTotal + dt
		if dtTotal >= 0.2 then
			dtTotal = 0
			updateMeter()
		end
	end)
end

return G
