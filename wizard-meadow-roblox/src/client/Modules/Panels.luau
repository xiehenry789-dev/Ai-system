-- Windows that open over the game, in the parchment style of the original: an elder's dialog with
-- the job on offer, a merchant's shop, and a note from the hidden story.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Panels = { open = nil }
local player = Players.LocalPlayer
local C = Color3.fromRGB
local PAPER, INK, FADED, RED, GOLD = C(246, 236, 210), C(44, 28, 14), C(120, 96, 70), C(150, 44, 30), C(196, 150, 70)
local BODY, TITLE = Enum.Font.Merriweather, Enum.Font.Fantasy
local HUD, remotes, resize

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function close()
	if resize then
		resize:Disconnect()
		resize = nil
	end
	if Panels.open then
		Panels.open:Destroy()
		Panels.open = nil
	end
end
Panels.close = close

-- a parchment card in the middle of the screen; returns the card and a list to fill
local function card(w, title, sub)
	close()
	local shade = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false, Modal = true, ZIndex = 45 }, HUD.gui)
	local c = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PAPER, BorderSizePixel = 0, ZIndex = 46 }, shade)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, c)
	new("UIStroke", { Color = C(122, 90, 54), Thickness = 2 }, c)
	new("UIGradient", { Color = ColorSequence.new(C(250, 240, 216), C(230, 214, 180)), Rotation = 90 }, c)
	new("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22), PaddingTop = UDim.new(0, 16), PaddingBottom = UDim.new(0, 18) }, c)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, c)
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Font = TITLE, TextSize = 26, TextColor3 = RED, Text = title, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, ZIndex = 47 }, c)
	if sub then
		new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = BODY, TextSize = 13, TextColor3 = FADED, Text = sub, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, ZIndex = 47 }, c)
	end
	new("Frame", { Size = UDim2.new(0.4, 0, 0, 2), BackgroundColor3 = GOLD, BorderSizePixel = 0, LayoutOrder = 3, ZIndex = 47 }, c)
	local scale = new("UIScale", {}, c)
	local function fit()
		local vs = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min((vs.X - 32) / w, (vs.Y - 30) / 530), 0.35, 1)
	end
	fit()
	resize = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	Panels.open = shade
	return c
end

local function para(parent, text, size, order, color, font)
	return new("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = font or BODY, TextSize = size, TextColor3 = color or INK,
		Text = text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 47 }, parent)
end

local function buttons(parent, list, order)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 47 }, parent)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Right }, row)
	for k, b in ipairs(list) do
		local btn = new("TextButton", { Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = b.primary and RED or C(92, 64, 40), Font = TITLE, TextSize = 18,
			TextColor3 = PAPER, Text = "   " .. b.text .. "   ", LayoutOrder = k, ZIndex = 48 }, row)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, btn)
		btn.Activated:Connect(b.fn)
	end
end

-- ── an elder ──
function Panels.dialog(d)
	local c = card(460, d.elder, d.place or d.village)
	para(c, d.text, 16, 4)
	if d.quest then
		local q = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C(236, 222, 190), BorderSizePixel = 0, LayoutOrder = 5, ZIndex = 47 }, c)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, q)
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }, q)
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, q)
		para(q, d.quest.name, 18, 1, RED, TITLE)
		para(q, d.quest.desc, 14, 2)
		para(q, "Reward: " .. d.quest.reward, 13, 3, FADED)
		if d.action ~= "accept" and d.quest.progress ~= "" then
			para(q, "Progress: " .. d.quest.progress, 13, 4, C(60, 110, 50))
		end
	end
	local list = {}
	local active, busy = Panels.open, false
	local function act(a)
		return function()
			if busy or Panels.open ~= active then return end
			busy = true
			local sent, res = pcall(function() return remotes.QuestAction:InvokeServer(a, d.village, d.quest.id) end)
			busy = false
			if Panels.open ~= active then return end
			if not sent then
				HUD.message("Could not reach the elder. Try again.", RED)
				return
			end
			if res then
				Panels.dialog(res)
			else
				close()
			end
		end
	end
	if d.action == "accept" then
		list[#list + 1] = { text = "Accept", primary = true, fn = act("accept") }
	elseif d.action == "turnin" then
		list[#list + 1] = { text = "Hand in", primary = true, fn = act("turnin") }
	end
	if d.pin then
		list[#list + 1] = { text = "Show route", primary = true, fn = function()
			require(script.Parent.Weather).setWaypoint(d.pin, d.location or "Job")
			close()
		end }
	end
	list[#list + 1] = { text = "Goodbye", fn = close }
	buttons(c, list, 9)
end

-- ── a merchant ──
function Panels.shop(s)
	local gold = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
	local c = card(420, "Merchant", s.village .. " · you have " .. (gold and gold.Value or 0) .. " gold")
	local active, busy = Panels.open, false
	for k, it in ipairs(s.items) do
		local row = new("TextButton", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C(236, 222, 190), Text = "", AutoButtonColor = true, LayoutOrder = 3 + k, ZIndex = 47 }, c)
		new("UICorner", { CornerRadius = UDim.new(0, 5) }, row)
		local dot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = it.color, BorderSizePixel = 0, ZIndex = 48 }, row)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		new("TextLabel", { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(0.7, 0, 1, 0), BackgroundTransparency = 1, Font = BODY, TextSize = 15, TextColor3 = INK, Text = it.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 48 }, row)
		new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.3, 0, 1, 0), BackgroundTransparency = 1, Font = TITLE, TextSize = 16, TextColor3 = C(150, 100, 20), Text = it.price .. " gold", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 48 }, row)
		row.Activated:Connect(function()
			if busy or active ~= Panels.open then return end
			busy = true
			local sent, ok, msg = pcall(function() return remotes.Buy:InvokeServer(it.id) end)
			busy = false
			if active ~= Panels.open then return end
			if not sent then
				HUD.message("The merchant is busy. Try again.", RED)
				return
			end
			HUD.message(msg, ok and C(235, 220, 180) or C(240, 160, 130))
			if ok then
				Panels.shop(s)
			end
		end)
	end
	buttons(c, { { text = "Done", fn = close } }, 40)
end

-- ── a note from the hidden story ──
function Panels.note(n)
	local c = card(480, n.title, n.by)
	for k, line in ipairs(n.text) do
		para(c, line, 16, 3 + k, INK)
	end
	buttons(c, { { text = "Put it away", fn = close } }, 40)
end

function Panels.start(hud, r)
	HUD, remotes = hud, r
	r.Dialog.OnClientEvent:Connect(Panels.dialog)
	r.Shop.OnClientEvent:Connect(Panels.shop)
	r.Note.OnClientEvent:Connect(Panels.note)
	UserInputService.InputBegan:Connect(function(input)
		if Panels.open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace) then
			close()
		end
	end)
end

return Panels
