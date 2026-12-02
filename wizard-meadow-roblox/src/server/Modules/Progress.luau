-- Levels, experience and gold, saved between visits.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Net = require(script.Parent.Net)
local Magic = require(script.Parent.Magic)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Progress = { onLevel = nil }
local C = Color3.fromRGB
local store
pcall(function()
	store = DataStoreService:GetDataStore("WizardMeadow_v1")
end)

local function stat(player, name)
	return player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild(name)
end

function Progress.load(player)
	local data
	if store then
		local ok, res = pcall(function()
			return store:GetAsync("p" .. player.UserId)
		end)
		if ok then
			data = res
		end
	end
	data = data or {}
	-- attributes first, so the title screen can trust them as soon as leaderstats appears
	player:SetAttribute("Level", data.level or 1)
	player:SetAttribute("XP", data.xp or 0)
	player:SetAttribute("Chapter", data.chapter or 1)
	player:SetAttribute("Wards", data.wards or 0)
	player:SetAttribute("Wardens", data.wardens or 0)
	player:SetAttribute("Ways", math.max(1, data.ways or 1))
	player:SetAttribute("Guardians", data.guardians or 0)
	player:SetAttribute("SeenIntro", data.seenIntro or false)
	Magic.load(player, data.magic)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local lv = Instance.new("IntValue")
	lv.Name = "Level"
	lv.Value = data.level or 1
	lv.Parent = ls
	local gold = Instance.new("IntValue")
	gold.Name = "Gold"
	gold.Value = data.gold or 0
	gold.Parent = ls
	ls.Parent = player
end

function Progress.reset(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	ls.Level.Value = 1
	ls.Gold.Value = 0
	player:SetAttribute("Level", 1)
	player:SetAttribute("XP", 0)
	player:SetAttribute("Chapter", 1)
	player:SetAttribute("Wards", 0)
	player:SetAttribute("Wardens", 0)
	player:SetAttribute("Ways", 1)
	player:SetAttribute("Guardians", 0)
	player:SetAttribute("SeenIntro", false)
	Magic.reset(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = 100
		hum.Health = 100
	end
end

function Progress.save(player)
	if not store or not stat(player, "Level") then
		return
	end
	local data = {
		level = stat(player, "Level").Value,
		gold = stat(player, "Gold").Value,
		xp = player:GetAttribute("XP"),
		chapter = player:GetAttribute("Chapter"),
		wards = player:GetAttribute("Wards"),
		wardens = player:GetAttribute("Wardens"),
		ways = player:GetAttribute("Ways"),
		guardians = player:GetAttribute("Guardians"),
		seenIntro = player:GetAttribute("SeenIntro"),
		magic = Magic.save(player),
	}
	pcall(function()
		store:SetAsync("p" .. player.UserId, data)
	end)
end

function Progress.addGold(player, n)
	local g = stat(player, "Gold")
	if g then
		g.Value = g.Value + n
		Net.notify(player, "+" .. n .. " gold", C(255, 217, 138))
	end
end

function Progress.addXP(player, n)
	local lv = stat(player, "Level")
	if not lv then
		return
	end
	local xp = (player:GetAttribute("XP") or 0) + n
	while xp >= Config.xpToNext(lv.Value) do
		xp = xp - Config.xpToNext(lv.Value)
		lv.Value = lv.Value + 1
		player:SetAttribute("Level", lv.Value)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.MaxHealth = 100 + (lv.Value - 1) * 12
			hum.Health = hum.MaxHealth
		end
		Net.notify(player, "Level " .. lv.Value, C(255, 233, 168), "banner")
		Net.notify(player, "Skill point gained · spend it to rank up a spell in your Grimoire (K)", C(242, 230, 202), "banner2")
		Magic.addPoint(player)
		if Progress.onLevel then
			Progress.onLevel(player, lv.Value)
		end
	end
	player:SetAttribute("XP", xp)
end

function Progress.start()
	local function joined(player)
		Progress.load(player)
		local function spawned(char)
			local hum = char:WaitForChild("Humanoid")
			hum.MaxHealth = 100 + ((player:GetAttribute("Level") or 1) - 1) * 12
			hum.Health = hum.MaxHealth
		end
		player.CharacterAdded:Connect(spawned)
		if player.Character then
			spawned(player.Character)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in ipairs(Players:GetPlayers()) do
		joined(p)
	end
	Players.PlayerRemoving:Connect(Progress.save)
	game:BindToClose(function()
		for _, p in ipairs(Players:GetPlayers()) do
			Progress.save(p)
		end
	end)
	-- a save every few minutes, in case
	task.spawn(function()
		while true do
			task.wait(180)
			for _, p in ipairs(Players:GetPlayers()) do
				Progress.save(p)
			end
		end
	end)
end

return Progress
