-- Levels, experience and gold, saved between visits.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Net = require(script.Parent.Net)
local Magic = require(script.Parent.Magic)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Levels = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Levels"))

local Progress = { onLevel = nil }
local C = Color3.fromRGB
local store
if game.GameId ~= 0 then
	pcall(function()
		store = DataStoreService:GetDataStore("WizardMeadow_v1")
	end)
end

local function stat(player, name)
	return player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild(name)
end

-- players whose save could not be read: never written over, so a DataStore outage cannot wipe them
local loadFailed, saving, pending, revisions = {}, {}, {}, {}
local function whole(v, default, limit)
	if type(v) ~= "number" or v ~= v or v < 0 or v == math.huge then
		return default
	end
	return math.min(math.floor(v), limit or 1000000000)
end
function Progress.load(player)
	local data
	if store then
		local ok, res
		for attempt = 1, 4 do
			ok, res = pcall(function()
				return store:GetAsync("p" .. player.UserId)
			end)
			if ok then
				break
			end
			if attempt < 4 then
				task.wait(attempt)
			end
		end
		if ok and (res == nil or type(res) == "table") then
			data = res
		else
			loadFailed[player] = true
			warn("[Wizard Meadow] could not load " .. player.Name .. "'s save; it will not be written over this visit: " .. tostring(res))
			Net.notify(player, "Your saved progress could not be loaded right now, so this visit will not be saved. Rejoin later to carry on.", C(255, 160, 130), "banner2")
		end
	end
	if player.Parent == nil then
		loadFailed[player] = nil
		return
	end
	player:SetAttribute("HasSave", data ~= nil)
	player:SetAttribute("SaveStatus", loadFailed[player] and "Offline" or (store and "Ready" or "Session"))
	data = data or {}
	revisions[player] = whole(data.revision, 0)
	data.level = math.max(1, whole(data.level, 1, Levels.MAX))
	data.xp = whole(data.xp, 0, Levels.xpToNext(data.level) - 1)
	data.gold = whole(data.gold, 0, 9007199254740991)
	data.chapter = math.max(1, whole(data.chapter, 1, #Config.Story))
	data.wards = whole(data.wards, 0, 7)
	data.wardens = whole(data.wardens, 0, 7)
	data.guardians = whole(data.guardians, 0, 4095)
	data.foes = whole(data.foes, 0, 127)
	data.ways = whole(data.ways, 1, 127)
	player:SetAttribute("Beacons", whole(data.beacons, data.chapter > 1 and 7 or 0, 7))
	-- attributes first, so the title screen can trust them as soon as leaderstats appears
	player:SetAttribute("Level", data.level or 1)
	player:SetAttribute("XP", data.xp or 0)
	player:SetAttribute("Chapter", data.chapter or 1)
	player:SetAttribute("Wards", data.wards or 0)
	player:SetAttribute("Wardens", data.wardens or 0)
	player:SetAttribute("Ways", math.max(1, data.ways or 1))
	player:SetAttribute("Guardians", data.guardians or 0)
	player:SetAttribute("SeenIntro", data.seenIntro or false)
	player:SetAttribute("Foes", data.foes or 0)
	player:SetAttribute("Quests2", data.quests2 or "")
	if type(data.restAt) == "number" then
		player:SetAttribute("RestAt", data.restAt)
	end
	if type(data.restName) == "string" then
		player:SetAttribute("RestName", data.restName)
	end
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
	player:SetAttribute("Beacons", 0)
	player:SetAttribute("Foes", 0)
	player:SetAttribute("Quests2", "")
	player:SetAttribute("RestAt", nil)
	player:SetAttribute("RestName", nil)
	local Rest = require(script.Parent.Rest)
	Rest.clearStain(player)
	Rest.refill(player)
	Magic.reset(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = 100
		hum.Health = 100
	end
end

local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in pairs(value) do
		out[k] = copy(v)
	end
	return out
end

function Progress.save(player)
	if not store or not stat(player, "Level") or loadFailed[player] or not player:GetAttribute("Playing") or not Magic.state[player] then
		return
	end
	local data = {
		level = stat(player, "Level").Value,
		gold = stat(player, "Gold").Value + (player:GetAttribute("StainGold") or 0),
		xp = player:GetAttribute("XP"),
		chapter = player:GetAttribute("Chapter"),
		wards = player:GetAttribute("Wards"),
		wardens = player:GetAttribute("Wardens"),
		ways = player:GetAttribute("Ways"),
		guardians = player:GetAttribute("Guardians"),
		seenIntro = player:GetAttribute("SeenIntro"),
		foes = player:GetAttribute("Foes"),
		quests2 = player:GetAttribute("Quests2"),
		restAt = player:GetAttribute("RestAt"),
		restName = player:GetAttribute("RestName"),
		magic = copy(Magic.save(player)),
		beacons = player:GetAttribute("Beacons"),
	}
	data.version = 3
	-- A leave during an autosave queues a complete, immutable final snapshot.
	pending[player] = data
	if saving[player] then
		return
	end
	saving[player] = true
	while pending[player] and not loadFailed[player] do
		local snapshot = pending[player]
		pending[player] = nil
		local expected = revisions[player] or 0
		snapshot.revision = expected + 1
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return store:UpdateAsync("p" .. player.UserId, function(prior)
					-- Refuse to replace progress written by a newer server.
					if prior ~= nil and (type(prior) ~= "table" or (prior.revision or 0) ~= expected) then
						return nil
					end
					return snapshot
				end)
			end)
			if ok then
				if result then
					revisions[player] = snapshot.revision
					player:SetAttribute("SaveStatus", "Saved")
				else
					loadFailed[player] = true
					player:SetAttribute("SaveStatus", "Offline")
					if player.Parent then
						Net.notify(player, "Another session saved this wizard. Rejoin to load that save.", C(255, 160, 130), "banner2")
					end
				end
				break
			end
			warn("[Wizard Meadow] Save failed for " .. player.Name .. " (try " .. attempt .. ") " .. tostring(result))
			if attempt < 3 then
				task.wait(attempt)
			else
				player:SetAttribute("SaveStatus", "Retrying")
				if player.Parent then
					Net.notify(player, "Save delayed. We'll try again automatically.", C(255, 190, 120), "banner2")
				end
			end
		end
	end
	saving[player], pending[player] = nil, nil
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
	while lv.Value < Levels.MAX and xp >= Config.xpToNext(lv.Value) do
		xp = xp - Config.xpToNext(lv.Value)
		lv.Value = lv.Value + 1
		player:SetAttribute("Level", lv.Value)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.MaxHealth = Levels.health(lv.Value)
			hum.Health = hum.MaxHealth
		end
		Net.notify(player, "Level " .. lv.Value, C(255, 233, 168), "banner")
		Net.notify(player, "Skill point gained · spend it to rank up a spell in your Grimoire (K)", C(242, 230, 202), "banner2")
		Magic.addPoint(player)
		require(script.Parent.Ach).bump(player, "level", nil, lv.Value)
		if Progress.onLevel then
			Progress.onLevel(player, lv.Value)
		end
	end
	player:SetAttribute("XP", lv.Value == Levels.MAX and 0 or xp)
end

function Progress.start()
	local function joined(player)
		Progress.load(player)
		if not player.Parent then
			return
		end
		require(script.Parent.Rest).refill(player)
		local function spawned(char)
			local hum = char:WaitForChild("Humanoid")
			hum.MaxHealth = Levels.health(player:GetAttribute("Level") or 1)
			hum.Health = hum.MaxHealth
		end
		player.CharacterAdded:Connect(spawned)
		if player.Character then
			spawned(player.Character)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(joined, p)
	end
	local savedOnLeave = {}
	Players.PlayerRemoving:Connect(function(p)
		if not savedOnLeave[p] then
			savedOnLeave[p] = true
			Progress.save(p)
		end
		while saving[p] do
			task.wait(0.1)
		end
		loadFailed[p], revisions[p], Magic.state[p] = nil, nil, nil
		task.delay(30, function()
			savedOnLeave[p] = nil
		end)
	end)
	game:BindToClose(function()
		-- every player at once, and wait for them all, so the server does not close mid-save
		local left = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if not savedOnLeave[p] then
				savedOnLeave[p] = true
				left = left + 1
				task.spawn(function()
					Progress.save(p)
					left = left - 1
				end)
			end
		end
		local t0 = os.clock()
		while (left > 0 or next(saving)) and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
	-- a save every few minutes, in case
	task.spawn(function()
		while true do
			task.wait(180)
			for _, p in ipairs(Players:GetPlayers()) do
				if not savedOnLeave[p] then
					task.spawn(Progress.save, p)
				end
			end
		end
	end)
end

return Progress
