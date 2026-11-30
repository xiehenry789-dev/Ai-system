-- Wizard Meadow, on your side: the title screen, first-person controls, the staff in your hand,
-- spells, the screen, Pip, the minimap, prompts, cutscenes and speech bubbles.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Modules = ReplicatedStorage:WaitForChild("ClientModules")
local HUD = require(Modules:WaitForChild("HUD"))
local Cutscene = require(Modules:WaitForChild("Cutscene"))
local Viewmodel = require(Modules:WaitForChild("Viewmodel"))
local Fairy = require(Modules:WaitForChild("Fairy"))
local Minimap = require(Modules:WaitForChild("Minimap"))
local Prompts = require(Modules:WaitForChild("Prompts"))
local Title = require(Modules:WaitForChild("Title"))
local RemoteFolder = ReplicatedStorage:WaitForChild("Remotes")
local Remotes = {}
for _, n in ipairs({ "Cast", "Notify", "Bubble", "Fade", "Story", "Begin" }) do
	Remotes[n] = RemoteFolder:WaitForChild(n)
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

HUD.build()
Minimap.build(HUD.play, HUD.new)
Prompts.start(HUD)
Viewmodel.start()
Fairy.start()
Fairy.visible = false

-- ── stats on screen ──
local function level()
	return player:GetAttribute("Level") or 1
end
local function refreshStats()
	local lv = level()
	HUD.level.Text = "Lv " .. lv
	local xp, need = player:GetAttribute("XP") or 0, Config.xpToNext(lv)
	HUD.xp.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
	local ls = player:FindFirstChild("leaderstats")
	HUD.gold.Text = "• " .. (ls and ls:FindFirstChild("Gold") and ls.Gold.Value or 0)
	for i, s in ipairs(Config.Spells) do
		HUD.slots[i].lock.Visible = lv < s.level
	end
	HUD.setObjective(player:GetAttribute("Chapter") or 1)
end
for _, a in ipairs({ "Level", "XP", "Chapter", "Wards" }) do
	player:GetAttributeChangedSignal(a):Connect(refreshStats)
end

local function watchHealth(char)
	local hum = char:WaitForChild("Humanoid")
	local function upd()
		HUD.hp.Size = UDim2.fromScale(math.clamp(hum.Health / hum.MaxHealth, 0, 1), 1)
		HUD.hpText.Text = tostring(math.floor(hum.Health + 0.5))
	end
	hum.HealthChanged:Connect(upd)
	hum:GetPropertyChangedSignal("MaxHealth"):Connect(upd)
	upd()
end
player.CharacterAdded:Connect(watchHealth)
if player.Character then
	task.spawn(watchHealth, player.Character)
end

-- ── spells ──
local selected = 1
local lastCast = {}

local function pickSpell(i)
	local s = Config.Spells[i]
	if s then
		selected = i
		HUD.setSelected(i)
		Viewmodel.setColor(s.color)
	end
end
pickSpell(1)

local function aimFrom(screenPos, isTouch)
	-- mouse positions include the top bar; touch positions do not
	local ray = isTouch and camera:ScreenPointToRay(screenPos.X, screenPos.Y) or camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, camera }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	return hit and hit.Position or (ray.Origin + ray.Direction * 200)
end

local playing = false
local function cast(screenPos, isTouch)
	if not playing or Cutscene.playing then
		return
	end
	local s = Config.Spells[selected]
	if level() < s.level then
		HUD.message(s.name .. " unlocks at level " .. s.level, C(230, 200, 160))
		return
	end
	local now = os.clock()
	if lastCast[s.id] and now - lastCast[s.id] < s.cooldown then
		return
	end
	lastCast[s.id] = now
	Viewmodel.cast()
	Remotes.Cast:FireServer(s.id, aimFrom(screenPos, isTouch), Viewmodel.tip())
end

for i, s in ipairs(HUD.slots) do
	s.button.Activated:Connect(function()
		pickSpell(i)
	end)
end

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for i, k in ipairs(KEYS) do
		if input.KeyCode == k then
			pickSpell(i)
		end
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		-- in first person the mouse is locked to the centre: you cast at the crosshair
		cast(camera.ViewportSize / 2)
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		cast(camera.ViewportSize / 2)
	elseif input.KeyCode == Enum.KeyCode.DPadRight or input.KeyCode == Enum.KeyCode.Q then
		pickSpell(selected % #Config.Spells + 1)
	elseif input.KeyCode == Enum.KeyCode.DPadLeft then
		pickSpell((selected - 2) % #Config.Spells + 1)
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
		pickSpell((selected - 1 - math.sign(input.Position.Z)) % #Config.Spells + 1)
	end
end)
-- on a phone, tap where you want the spell to land
UserInputService.TouchTapInWorld:Connect(function(pos, processed)
	if not processed then
		cast(pos, true)
	end
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for i, s in ipairs(Config.Spells) do
		local t = lastCast[s.id] and (now - lastCast[s.id]) / s.cooldown or 1
		HUD.slots[i].cd.Size = UDim2.fromScale(1, math.clamp(1 - t, 0, 1))
	end
	Viewmodel.visible = playing and not Cutscene.playing
	Fairy.visible = playing and not Cutscene.playing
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
end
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
Remotes.Story.OnClientEvent:Connect(function(chapter, event)
	Cutscene.play(event, function()
		local c = Config.Story[chapter]
		if c and event ~= "ending" then
			HUD.showBanner(HUD.banner, c.title, C(235, 196, 110))
			HUD.showBanner(HUD.banner2, c.objective, C(242, 230, 202))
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
