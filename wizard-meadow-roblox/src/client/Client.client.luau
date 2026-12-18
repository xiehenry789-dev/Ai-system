-- Wizard Meadow, on your side: the title screen, first-person controls, the staff in your hand,
-- spells, the screen, Pip, the minimap, prompts, cutscenes and speech bubbles.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Leave Roblox chat and the system menu available alongside the custom HUD.
task.spawn(function()
	local starter = game:GetService("StarterGui")
	for _, kind in ipairs({ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health }) do
		for _ = 1, 4 do
			if pcall(function() starter:SetCoreGuiEnabled(kind, false) end) then break end
			task.wait(0.25)
		end
	end
end)

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Modules = ReplicatedStorage:WaitForChild("ClientModules")
local HUD = require(Modules:WaitForChild("HUD"))
local Cutscene = require(Modules:WaitForChild("Cutscene"))
local Viewmodel = require(Modules:WaitForChild("Viewmodel"))
local Fairy = require(Modules:WaitForChild("Fairy"))
local Minimap = require(Modules:WaitForChild("Minimap"))
local Prompts = require(Modules:WaitForChild("Prompts"))
local Title = require(Modules:WaitForChild("Title"))
local Grimoire = require(Modules:WaitForChild("Grimoire"))
local Looks = require(Modules:WaitForChild("Looks"))
Looks.start()
local Movement = require(Modules:WaitForChild("Movement"))
local Panels = require(Modules:WaitForChild("Panels"))
local Weather = require(Modules:WaitForChild("Weather"))
local Biomes = require(Modules:WaitForChild("Biomes"))
local WorldMap = require(Modules:WaitForChild("WorldMap"))
local Bag = require(Modules:WaitForChild("Bag"))
local SpellFX = require(Modules:WaitForChild("SpellFX"))
local Perf = require(Modules:WaitForChild("Perf"))
SpellFX.start()
local Book = require(ReplicatedStorage.Shared:WaitForChild("Spellbook"))
local RemoteFolder = ReplicatedStorage:WaitForChild("Remotes")
local Remotes = {}
for _, n in ipairs({ "Cast", "Notify", "Bubble", "Fade", "Story", "Begin", "BookState", "Move", "BookAction", "Dialog", "Shop", "Note", "Waypoint", "UsePotion", "QuestAction", "Buy" }) do
	Remotes[n] = RemoteFolder:WaitForChild(n)
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

HUD.build()
local minimap = Minimap.build(HUD.play, HUD.new)
Perf.start(HUD)
Biomes.start(HUD)
require(Modules:WaitForChild("Soundscape")).start()
require(Modules:WaitForChild("Wilds")).start()
require(Modules:WaitForChild("Ambient")).start()
WorldMap.start(HUD)
Movement.start()
Viewmodel.start()
Fairy.start()
Fairy.visible = false

-- ── stats on screen ──
local function level()
	return player:GetAttribute("Level") or 1
end
local TweenService = game:GetService("TweenService")
local lastLevel, lastXP = nil, nil
local function popXP(text, color)
	HUD.xpPop.Text = text
	HUD.xpPop.TextColor3 = color
	HUD.xpPop.TextTransparency = 0
	HUD.xpPop.TextStrokeTransparency = 0.3
	HUD.xpPop.Position = UDim2.new(0.5, 0, 0, -2)
	TweenService:Create(HUD.xpPop, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, -26), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end
local function refreshStats()
	local lv = level()
	HUD.level.Text = tostring(lv)
	HUD.level.TextSize = lv >= 1000 and 13 or lv >= 100 and 16 or 22
	local L = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Levels"))
	local xp, need = player:GetAttribute("XP") or 0, Config.xpToNext(lv)
	HUD.xpText.Text = lv >= L.MAX and "Level 1000 · the greatest wizard of Meadowvale" or (L.short(xp) .. " / " .. L.short(need) .. " XP")
	TweenService:Create(HUD.xp, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(lv >= L.MAX and 1 or math.clamp(xp / need, 0, 1), 1) }):Play()
	if lastLevel and lv > lastLevel then
		-- a level: the badge flashes and swells
		popXP("LEVEL " .. lv .. "!", Color3.fromRGB(255, 236, 140))
		local sc = HUD.levelBadge:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", HUD.levelBadge)
		sc.Scale = 1.6
		TweenService:Create(sc, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		HUD.levelBadge.BackgroundColor3 = Color3.fromRGB(255, 220, 120)
		TweenService:Create(HUD.levelBadge, TweenInfo.new(0.8), { BackgroundColor3 = Color3.fromRGB(120, 36, 24) }):Play()
	elseif lastXP and lastLevel == lv and xp > lastXP then
		popXP("+" .. require(game:GetService("ReplicatedStorage").Shared.Levels).short(xp - lastXP) .. " XP", Color3.fromRGB(235, 196, 110))
	end
	lastLevel, lastXP = lv, xp
	local ls = player:FindFirstChild("leaderstats")
	HUD.gold.Text = "● " .. (ls and ls:FindFirstChild("Gold") and ls.Gold.Value or 0) .. " gold"
	
end
for _, a in ipairs({ "Level", "XP", "Chapter", "Wards", "Wardens" }) do
	player:GetAttributeChangedSignal(a):Connect(refreshStats)
end

local function watchHealth(char)
	local hum = char:WaitForChild("Humanoid")
	local function upd()
		local f = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
		HUD.hp.Size = UDim2.fromScale(f, 1)
		-- the pale part shows what you just lost, then catches up
		TweenService:Create(HUD.hpLag, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.25), { Size = UDim2.fromScale(f, 1) }):Play()
		HUD.hpText.Text = math.floor(hum.Health + 0.5) .. " / " .. math.floor(hum.MaxHealth + 0.5)
	end
	hum.HealthChanged:Connect(upd)
	hum:GetPropertyChangedSignal("MaxHealth"):Connect(upd)
	upd()
end
player.CharacterAdded:Connect(watchHealth)
if player.Character then
	task.spawn(watchHealth, player.Character)
end

-- ── spells: five slots, filled from the Grimoire ──
local selected = 1
local lastCast = {}
local book = nil -- the latest copy of your Grimoire from the server
local playing = false -- false on the title screen
-- rolling, flasks, the great foes' bar and the big words across the screen
local function canAct()
	return playing and not Cutscene.playing and not WorldMap.open and not Bag.open and not Grimoire.open and not Panels.open
end
local Trials = require(Modules:WaitForChild("Trials"))
Trials.start(HUD, Movement, canAct)
Prompts.start(HUD, canAct)
require(Modules:WaitForChild("Guide")).start(HUD, minimap)
require(Modules:WaitForChild("Starlight")).start(Viewmodel, canAct)
require(Modules:WaitForChild("Layout")).start(HUD, minimap, Movement, Trials)

local function slotSpell(k)
	local idx = book and book.equip[k] or 0
	return idx > 0 and idx or nil
end

local function cycle(step)
	for n = 1, 5 do
		local k = (selected - 1 + step * n) % 5 + 1
		if slotSpell(k) then return k end
	end
	return selected
end
local function pickSpell(i)
	if not slotSpell(i) then
		return
	end
	local changed = i ~= selected or HUD.activeSpell ~= slotSpell(i)
	selected = i
	HUD.activeSpell = slotSpell(i)
	HUD.setSelected(i)
	local idx = slotSpell(i)
	if idx and changed then
		Viewmodel.setColor(Book.Spells[idx].color)
	end
end

-- the jobs you are on, and your potions, from your Grimoire state
local function refreshJobs(st)
	local lines = {}
	for id, q in pairs(st.quests or {}) do
		local def = Config.Quests[id]
		if def and q.state == "active" then
			local g, prog = def.goal, ""
			if g.type == "kill" then
				prog = (q.n or 0) .. "/" .. g.n
			elseif g.type == "item" then
				prog = math.min(st.inv[g.what] or 0, g.n) .. "/" .. g.n
			elseif g.type == "camp" then
				prog = (q.n or 0) >= 1 and "done" or "camp"
			elseif g.type == "visit" then
				prog = (q.n or 0) >= 1 and "found" or "find it"
			end
			lines[#lines + 1] = def.name .. "  ·  " .. prog .. (q.where and ("\n   " .. q.where) or "")
		end
	end
	HUD.jobs.Text = table.concat(lines, "\n")
	local p, b = st.inv.potion or 0, st.inv.bigpotion or 0
	HUD.potions.Text = (p + b > 0) and ((UserInputService.TouchEnabled and "" or "H  ") .. (p + b) .. (p + b == 1 and " potion" or " potions")) or ""
end

local function onBook(st)
	book = st
	Bag.refresh()
	refreshJobs(st)
	if st.study then
		-- remember when we heard, so the countdown can carry on between updates
		st.study.t0 = st.study.t
		st.study.at = os.clock()
	end
	HUD.setEquip(st.equip)
	pickSpell(slotSpell(selected) and selected or cycle(1))
	Grimoire.setState(st)
end
Remotes.BookState.OnClientEvent:Connect(onBook)
task.spawn(function()
	local ok, st = pcall(function() return Remotes.BookAction:InvokeServer("get") end)
	if ok and type(st) == "table" and not book then
		onBook(st)
	end
end)

Panels.start(HUD, Remotes)

-- monsters' names in the colour of how dangerous they are to you: grey, green, white, orange, red
task.spawn(function()
	local Levels = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Levels"))
	local COL = { trivial = C(150, 150, 150), easy = C(140, 230, 120), even = C(255, 244, 225), hard = C(255, 170, 70), deadly = C(255, 70, 60) }
	while true do
		task.wait(0.6)
		local mine = player:GetAttribute("Level") or 1
		local folder = workspace:FindFirstChild("Enemies")
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				local lv = m:GetAttribute("Level")
				local root = lv and m:FindFirstChild("HumanoidRootPart")
				local gui = root and root:FindFirstChildOfClass("BillboardGui")
				local title = gui and gui:FindFirstChild("Title")
				if title then
					local d = Levels.danger(lv, mine)
					title.TextColor3 = COL[d]
					if d ~= "deadly" then
						title.Text = string.gsub(title.Text, "^☠ ", "")
					elseif not string.find(title.Text, "☠") then
						title.Text = "☠ " .. title.Text
					end
				end
			end
		end
	end
end)
Bag.start(HUD, function()
	return book
end, Remotes)

-- the Book, Bag and Map buttons, and Left Alt to free the cursor for them
local function openOnly(which)
	if which ~= "book" and Grimoire.open then
		Grimoire.toggle()
	end
	if which ~= "bag" then
		Bag.close()
	end
	if which ~= "map" and WorldMap.open then
		WorldMap.close()
	end
	Panels.close()
end
HUD.menu.book.Activated:Connect(function()
	if playing and not Cutscene.playing then
		openOnly("book")
		Grimoire.toggle()
	end
end)
HUD.menu.bag.Activated:Connect(function()
	if playing and not Cutscene.playing then
		openOnly("bag")
		Bag.toggle()
	end
end)
HUD.menu.map.Activated:Connect(function()
	if playing and not Cutscene.playing then
		openOnly("map")
		WorldMap.toggle()
	end
end)
local cursorFree = false
local holding = false
local pointer = HUD.new("TextButton", { Name = "Pointer", Modal = true, Visible = false, Size = UDim2.fromOffset(1, 1), Text = "", BackgroundTransparency = 1 }, HUD.gui)
RunService:BindToRenderStep("WizardCursor", Enum.RenderPriority.Last.Value, function()
	local alt = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
	Movement.blocked = not canAct()
	pointer.Visible = canAct() and alt
	cursorFree = not canAct() or alt
	if cursorFree then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		holding = false
	else
		UserInputService.MouseIconEnabled = false
	end
end)
Weather.start()
Remotes.Waypoint.OnClientEvent:Connect(function(pos, label, viaRealm)
	Weather.setWaypoint(pos, label, viaRealm)
	HUD.message("Waypoint: " .. label, C(255, 214, 140))
end)
local feedback = HUD.new("TextLabel", { Visible = false, ZIndex = 60, BackgroundColor3 = C(15, 35, 41),
	BackgroundTransparency = 0.04, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true,
	Size = UDim2.new(0.82, 0, 0, 52), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Text = "" }, HUD.gui)
HUD.new("UICorner", { CornerRadius = UDim.new(0, 11) }, feedback)
HUD.new("UISizeConstraint", { MaxSize = Vector2.new(548, 70) }, feedback)
local recentAction = 0
Grimoire.start(HUD, function(action, i, slot)
	local success, ok, msg = pcall(function() return Remotes.BookAction:InvokeServer(action, i, slot) end)
	if not success then msg, ok = "The book is busy. Try again.", false end
	if msg then
		local color = ok and C(235, 220, 180) or C(250, 164, 132)
		if Grimoire.open then
			recentAction = recentAction + 1
			local id = recentAction
			feedback.Text, feedback.TextColor3, feedback.Visible = msg, color, true
			task.delay(2.6, function()
				if recentAction == id then feedback.Visible = false end
			end)
		else
			HUD.message(msg, color)
		end
	end
end)

-- a ring on the ground where area spells will land, in the colour of the spell
local reticle = Instance.new("Part")
reticle.Name = "AimRing"
reticle.Shape = Enum.PartType.Cylinder
reticle.Anchored = true
reticle.CanCollide = false
reticle.CanQuery = false
reticle.CanTouch = false
reticle.CastShadow = false
reticle.Material = Enum.Material.Neon
reticle.Transparency = 0.6
local AREA = { Rune = true, Thrown = true }

local function aimFrom(screenPos, isTouch)
	-- mouse positions include the top bar; touch positions do not
	local ray = isTouch and camera:ScreenPointToRay(screenPos.X, screenPos.Y) or camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, camera, reticle }
	-- see through invisible helpers, glass, leaves and water-like parts you could walk through
	local skip = { player.Character, camera, reticle }
	for _ = 1, 8 do
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
		if not hit then
			break
		end
		local p = hit.Instance
		if p:IsA("BasePart") and not p.CanCollide and (p.Transparency > 0.5 or p.LocalTransparencyModifier > 0.5 or p.Material == Enum.Material.Glass) then
			table.insert(skip, p)
			params.FilterDescendantsInstances = skip
		else
			return hit.Position
		end
	end
	return ray.Origin + ray.Direction * 200
end

local function cast(screenPos, isTouch)
	if not canAct() or UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then
		return
	end
	local idx = slotSpell(selected)
	if not idx then
		HUD.message("Nothing in slot " .. selected .. ". Equip a spell from your Grimoire (K).", C(230, 200, 160))
		return
	end
	local now = os.clock()
	local cd = Book.cooldown(idx, book.rank[idx])
	if lastCast[idx] and now - lastCast[idx] < cd then
		return
	end
	lastCast[idx] = now
	local spell = Book.Spells[idx]
	Viewmodel.cast(idx)
	SpellFX.muzzle(Viewmodel.tip(), spell.color)
	Movement.kick(Book.Forms[spell.form] == "Rune")
	if spell.form == "empower" and spell.school == "wind" then
		Movement.haste(8 + spell.tier * 2)
	end
	Remotes.Cast:FireServer(selected, aimFrom(screenPos, isTouch), Viewmodel.tip())
end

for i, s in ipairs(HUD.slots) do
	s.button.Activated:Connect(function()
		if canAct() then
			if slotSpell(i) then
				pickSpell(i)
			else
				Grimoire.openBook(3)
			end
		end
	end)
end

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if not playing or Cutscene.playing then return end
	local key = input.KeyCode
	if key == Enum.KeyCode.B then
		openOnly("bag")
		Bag.toggle()
		return
	elseif key == Enum.KeyCode.K or key == Enum.KeyCode.ButtonY then
		openOnly("book")
		Grimoire.toggle()
		return
	elseif key == Enum.KeyCode.M or key == Enum.KeyCode.ButtonSelect then
		openOnly("map")
		WorldMap.toggle()
		return
	elseif not canAct() then
		if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Backspace then openOnly(nil) end
		return
	elseif key == Enum.KeyCode.H then
		Remotes.UsePotion:FireServer()
		return
	end
	for i, k in ipairs(KEYS) do
		if input.KeyCode == k then
			pickSpell(i)
		end
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		-- in first person the mouse is locked to the centre: you cast at the crosshair,
		-- and holding the button keeps casting as fast as the spell allows
		holding = true
		cast(camera.ViewportSize / 2)
	elseif input.KeyCode == Enum.KeyCode.DPadRight or input.KeyCode == Enum.KeyCode.Q then
		pickSpell(cycle(1))
	elseif input.KeyCode == Enum.KeyCode.DPadLeft then
		pickSpell(cycle(-1))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		holding = false
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if not processed and canAct() and input.UserInputType == Enum.UserInputType.MouseWheel then
		pickSpell(cycle(-math.sign(input.Position.Z)))
	end
end)
-- on a phone, tap where you want the spell to land
UserInputService.TouchTapInWorld:Connect(function(pos, processed)
	if not processed then
		cast(pos, true)
	end
end)

-- dash, leap and glide spells push you on your own machine, which moves your character
Remotes.Move.OnClientEvent:Connect(function(kind, dir)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.zAxis
	if kind == "knock" then
		root.AssemblyLinearVelocity = dir
		return
	end
	if kind == "dash" then
		root.AssemblyLinearVelocity = flat * 120 + Vector3.new(0, 8, 0)
	elseif kind == "leap" then
		root.AssemblyLinearVelocity = flat * 40 + Vector3.new(0, 42, 0)
	elseif kind == "glide" then
		root.AssemblyLinearVelocity = flat * 26 + Vector3.new(0, 34, 0)
		local att = Instance.new("Attachment")
		att.Parent = root
		local lift = Instance.new("VectorForce")
		lift.Attachment0 = att
		lift.RelativeTo = Enum.ActuatorRelativeTo.World
		lift.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * 0.82, 0)
		lift.Parent = root
		task.delay(7, function()
			lift:Destroy()
			att:Destroy()
		end)
	end
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for k, slot in ipairs(HUD.slots) do
		local idx = slotSpell(k)
		local t = 1
		if idx and lastCast[idx] then
			t = (now - lastCast[idx]) / Book.cooldown(idx, book.rank[idx])
		end
		slot.cd.Size = UDim2.fromScale(1, math.clamp(1 - t, 0, 1))
		slot.seconds.Text = idx and t < 1 and string.format("%.1f", (1 - t) * Book.cooldown(idx, book.rank[idx])) or ""
	end
	Viewmodel.visible = canAct()
	if holding then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2) then
			cast(camera.ViewportSize / 2)
		else
			holding = false
		end
	end
	-- the landing ring for area spells
	local ri = canAct() and slotSpell(selected)
	local rs = ri and Book.Spells[ri]
	if rs and AREA[Book.Forms[rs.form]] and not UserInputService.TouchEnabled then
		local at = aimFrom(camera.ViewportSize / 2)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (at - root.Position).Magnitude > 160 and rs.rune then
			at = root.Position + (at - root.Position).Unit * 160
		end
		local d = rs.radius * 2 * (1 + 0.08 * ((book.rank[ri] or 1) - 1))
		reticle.Size = Vector3.new(0.15, d, d)
		reticle.CFrame = CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
		reticle.Color = Book.Schools[rs.school].color
		reticle.Parent = camera
	else
		reticle.Parent = nil
	end
	Fairy.visible = canAct()
	-- what you are studying, counting down
	local st = book and book.study
	if st then
		st.t = st.t0 + (now - st.at)
		local left = math.max(0, math.floor(st.dur - st.t))
		HUD.studying.Text = "Studying " .. Book.Spells[st.i].name .. " · " .. (left >= 60 and (math.floor(left / 60) .. "m " .. left % 60 .. "s") or (left .. "s"))
	else
		HUD.studying.Text = ""
	end
end)

-- ── messages from the server ──
Remotes.Notify.OnClientEvent:Connect(function(kind, text, color)
	if kind == "banner" then
		HUD.showBanner(HUD.banner, text, color)
	elseif kind == "banner2" then
		HUD.showBanner(HUD.banner2, text, color)
	else
		HUD.message(text, color)
	end
end)

Remotes.Bubble.OnClientEvent:Connect(function(part, text)
	if not part then
		return
	end
	local ok = pcall(function()
		TextChatService:DisplayBubble(part, text)
	end)
	if not ok then
		local g = Instance.new("BillboardGui")
		g.Size = UDim2.fromOffset(260, 64)
		g.StudsOffset = Vector3.new(0, 3, 0)
		g.Parent = part
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = C(242, 230, 202)
		l.TextColor3 = C(42, 26, 12)
		l.TextWrapped = true
		l.Font = Enum.Font.Merriweather
		l.TextSize = 14
		l.Text = text
		l.Parent = g
		task.delay(5, function()
			g:Destroy()
		end)
	end
end)

Remotes.Fade.OnClientEvent:Connect(function(t)
	HUD.fade(true, 0.6)
	task.delay(t or 1.2, function()
		HUD.fade(false, 0.9)
	end)
end)

-- ── Pip's tips ──
local tip = 0
local function showTip()
	tip = tip + 1
	if tip > #Config.PipTips then
		HUD.pip.Visible = false
		return
	end
	HUD.pip.Visible = true
	HUD.pipText.Text = Config.PipTips[tip]
	HUD.pipCount.Text = tip .. " / " .. #Config.PipTips
	local current = tip
	task.delay(11, function()
		if tip == current then HUD.pip.Visible = false end
	end)
end
player:GetAttributeChangedSignal("Beacons"):Connect(function()
	if playing and player:GetAttribute("Beacons") == 7 and tip == 1 then showTip() end
end)
HUD.pipNext.Activated:Connect(showTip)
HUD.pipSkip.Activated:Connect(function()
	tip = #Config.PipTips
	HUD.pip.Visible = false
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and HUD.pip.Visible and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then
		showTip()
	elseif not processed and HUD.pip.Visible and input.KeyCode == Enum.KeyCode.T then
		tip = #Config.PipTips
		HUD.pip.Visible = false
	end
end)

-- ── the story ──
Remotes.Story.OnClientEvent:Connect(function(chapter, event, serial)
	openOnly(nil)
	Cutscene.play(event, function()
		RemoteFolder.Act:FireServer("sceneDone", serial)
		local c = Config.Story[chapter]
		if c and event ~= "ending" then
			HUD.showBanner(HUD.banner, c.title, C(235, 196, 110))
			HUD.showBanner(HUD.banner2, event == "waking" and "Cast Fireball at the floating lanterns." or c.objective, C(242, 230, 202))
		end
		refreshStats()
		if event == "waking" and tip == 0 then
			showTip()
		end
	end)
end)

-- ── the title screen first, once the loading screen has gone ──
if not player:GetAttribute("LoadingDone") then
	player:GetAttributeChangedSignal("LoadingDone"):Wait()
end
player:WaitForChild("leaderstats"):WaitForChild("Gold").Changed:Connect(refreshStats)
refreshStats()
Title.show(HUD, function(fresh)
	playing = true
	Remotes.Begin:FireServer(fresh)
	refreshStats()
	if not fresh and tip == 0 then
		-- returning players get their bearings back
		HUD.showBanner(HUD.banner, (Config.Story[player:GetAttribute("Chapter") or 1] or Config.Story[1]).title, C(235, 196, 110))
	end
end)
