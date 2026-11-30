-- Wizard Meadow, on your side: controls, spells, the screen, Pip, cutscenes and speech bubbles.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Modules = ReplicatedStorage:WaitForChild("ClientModules")
local HUD = require(Modules:WaitForChild("HUD"))
local Cutscene = require(Modules:WaitForChild("Cutscene"))
local RemoteFolder = ReplicatedStorage:WaitForChild("Remotes")
local Remotes = {}
for _, n in ipairs({ "Cast", "Notify", "Bubble", "Fade", "Story" }) do
	Remotes[n] = RemoteFolder:WaitForChild(n)
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Color3.fromRGB

HUD.build()

-- ── stats on screen ──
local function level()
	return player:GetAttribute("Level") or 1
end
local function refreshStats()
	local lv = level()
	HUD.level.Text = "Level " .. lv
	local xp, need = player:GetAttribute("XP") or 0, Config.xpToNext(lv)
	HUD.xp.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
	HUD.xpText.Text = xp .. " / " .. need .. " XP"
	local ls = player:FindFirstChild("leaderstats")
	HUD.gold.Text = (ls and ls:FindFirstChild("Gold") and ls.Gold.Value or 0) .. " gold"
	for i, s in ipairs(Config.Spells) do
		HUD.slots[i].lock.Visible = lv < s.level
	end
	HUD.setObjective(player:GetAttribute("Chapter") or 1)
end
for _, a in ipairs({ "Level", "XP", "Chapter", "Wards" }) do
	player:GetAttributeChangedSignal(a):Connect(refreshStats)
end
task.spawn(function()
	local ls = player:WaitForChild("leaderstats")
	ls:WaitForChild("Gold").Changed:Connect(refreshStats)
	refreshStats()
end)

local function watchHealth(char)
	local hum = char:WaitForChild("Humanoid")
	local function upd()
		HUD.hp.Size = UDim2.fromScale(math.clamp(hum.Health / hum.MaxHealth, 0, 1), 1)
		HUD.hpText.Text = math.floor(hum.Health + 0.5) .. " / " .. math.floor(hum.MaxHealth)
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
HUD.setSelected(selected)

local function aimFrom(screenPos, isTouch)
	-- mouse positions include the top bar; touch positions do not
	local ray = isTouch and camera:ScreenPointToRay(screenPos.X, screenPos.Y) or camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	return hit and hit.Position or (ray.Origin + ray.Direction * 200)
end

local function cast(screenPos, isTouch)
	if Cutscene.playing then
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
	Remotes.Cast:FireServer(s.id, aimFrom(screenPos, isTouch))
end

local function pickSpell(i)
	if Config.Spells[i] then
		selected = i
		HUD.setSelected(i)
	end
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
		cast(UserInputService:GetMouseLocation())
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		cast(camera.ViewportSize / 2)
	elseif input.KeyCode == Enum.KeyCode.DPadRight then
		pickSpell(selected % #Config.Spells + 1)
	elseif input.KeyCode == Enum.KeyCode.DPadLeft then
		pickSpell((selected - 2) % #Config.Spells + 1)
	end
end)
-- on a phone, tap the ground to cast there
UserInputService.TouchTapInWorld:Connect(function(pos, processed)
	if not processed then
		cast(pos, true)
	end
end)

-- cooldown shading on the spell bar
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for i, s in ipairs(Config.Spells) do
		local t = lastCast[s.id] and (now - lastCast[s.id]) / s.cooldown or 1
		HUD.slots[i].cd.Size = UDim2.fromScale(1, math.clamp(1 - t, 0, 1))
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
		-- older chat: a simple floating label instead
		local g = Instance.new("BillboardGui")
		g.Size = UDim2.fromOffset(260, 60)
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

-- ── Pip: a little fairy who floats at your shoulder and teaches you the basics ──
local pip = Instance.new("Part")
pip.Shape = Enum.PartType.Ball
pip.Size = Vector3.new(0.6, 0.6, 0.6)
pip.Material = Enum.Material.Neon
pip.Color = C(255, 170, 210)
pip.Anchored = true
pip.CanCollide = false
pip.CanQuery = false
pip.CastShadow = false
pip.Parent = workspace
local pipLight = Instance.new("PointLight")
pipLight.Color = C(255, 190, 220)
pipLight.Range = 10
pipLight.Brightness = 1.2
pipLight.Parent = pip
for _, sx in ipairs({ -1, 1 }) do
	local wing = Instance.new("Part")
	wing.Size = Vector3.new(0.9, 0.6, 0.05)
	wing.Material = Enum.Material.Glass
	wing.Transparency = 0.4
	wing.Color = C(220, 240, 255)
	wing.CanCollide = false
	wing.CanQuery = false
	wing.Anchored = true
	wing.Name = sx < 0 and "WingL" or "WingR"
	wing.Parent = pip
end
local pipPos = Vector3.zero
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local t = os.clock()
	local want = head.Position + head.CFrame.RightVector * 2.4 + Vector3.new(0, 1.2 + math.sin(t * 2) * 0.3, 0)
	pipPos = pipPos:Lerp(want, math.min(1, dt * 4))
	pip.CFrame = CFrame.new(pipPos) * CFrame.Angles(0, head.Orientation.Y * math.pi / 180, 0)
	local flap = math.sin(t * 30) * 0.6
	pip.WingL.CFrame = pip.CFrame * CFrame.new(-0.45, 0.1, 0.1) * CFrame.Angles(0, flap, 0.4)
	pip.WingR.CFrame = pip.CFrame * CFrame.new(0.45, 0.1, 0.1) * CFrame.Angles(0, -flap, -0.4)
end)

local tip = 0
local function showTip()
	tip = tip + 1
	if tip > #Config.PipTips then
		HUD.pip.Visible = false
		return
	end
	HUD.pip.Visible = true
	HUD.pipText.Text = Config.PipTips[tip]
end
HUD.pipNext.Activated:Connect(showTip)
HUD.pipSkip.Activated:Connect(function()
	tip = #Config.PipTips
	HUD.pip.Visible = false
end)

-- ── the story ──
Remotes.Story.OnClientEvent:Connect(function(chapter, event)
	Cutscene.play(event, function()
		local c = Config.Story[chapter]
		if c then
			HUD.showBanner(HUD.banner, c.title, C(255, 233, 168))
			HUD.showBanner(HUD.banner2, c.objective, C(255, 240, 210))
		end
		refreshStats()
		if event == "waking" and tip == 0 then
			showTip()
		end
	end)
end)
