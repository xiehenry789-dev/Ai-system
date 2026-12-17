-- The story, one chapter at a time, for each player:
-- 1 The Waking (reach level 3) · 2 Crown Hollow (end the King) · 3 The Wardens (free them,
-- relight their stones) · 4 Meadowvale (the wards burn; the Rift opens).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(script.Parent.Net)
local Util = require(script.Parent.Util)
local World = require(script.Parent.World)
local Progress = require(script.Parent.Progress)
local Magic = require(script.Parent.Magic)
local Ach = require(script.Parent.Ach)
local Quests = require(script.Parent.Quests)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Story = {}
local C = Color3.fromRGB

local function showScene(player, chapter, event)
	local serial = (player:GetAttribute("SceneNumber") or 0) + 1
	player:SetAttribute("SceneNumber", serial)
	player:SetAttribute("InScene", serial)
	Net.get("Story"):FireClient(player, chapter, event, serial)
	task.delay(event == "kingDone" and 28 or event == "waking" and 26 or 20, function()
		if player.Parent and player:GetAttribute("InScene") == serial then
			player:SetAttribute("InScene", nil)
		end
	end)
end

local function setChapter(player, n, event)
	if (player:GetAttribute("Chapter") or 1) >= n then
		return
	end
	player:SetAttribute("Chapter", n)
	showScene(player, n, event)
end

local function bit(mask, i)
	return math.floor((mask or 0) / 2 ^ (i - 1)) % 2 == 1
end

local function count(mask)
	local n = 0
	for i = 1, 3 do
		if bit(mask, i) then
			n = n + 1
		end
	end
	return n
end

function Story.start()
	-- leaving the title screen: a fresh start wipes progress; the opening plays the first time
	Net.get("Begin").OnServerEvent:Connect(function(player, fresh)
		if type(fresh) ~= "boolean" or player:GetAttribute("Playing") or not Magic.state[player] then
			return
		end
		if fresh and player:GetAttribute("HasSave") then
			Progress.reset(player)
		end
		player:SetAttribute("Playing", true)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
		if not fresh then
			task.spawn(require(script.Parent.Rest).arrive, player, char)
		end
		if not player:GetAttribute("SeenIntro") then
			player:SetAttribute("SeenIntro", true)
			showScene(player, 1, "waking")
		end
		Magic.push(player)
		Ach.check(player)
	end)
	Net.get("Act").OnServerEvent:Connect(function(player, what, serial)
		if what == "sceneDone" and serial == player:GetAttribute("InScene") then
			player:SetAttribute("InScene", nil)
		end
	end)
	-- chapter 1 ends at level 3; every level may unlock something
	Progress.onLevel = function(player, level)
		if level >= 3 then
			setChapter(player, 2, "hollow")
		end
		Ach.check(player)
	end
	-- the ward stones: hold E to relight one once its Warden is free
	for i, w in ipairs(World.wardParts) do
		local prompt = Util.prompt(w.stone, "Relight the ward", "Ward stone", 2.5, 12)
		prompt.Triggered:Connect(function(player)
			local root = Util.alive(player)
			if not root or (root.Position - w.stone.Position).Magnitude > 17 then return end
			local guardian = Config.Guardians[i]
			if (player:GetAttribute("Chapter") or 1) < 3 then
				Net.notify(player, "The stone is cold. Something else has to fall first.", C(220, 210, 255))
				return
			end
			if not bit(player:GetAttribute("Wardens"), i) then
				Net.notify(player, guardian.name .. " still holds this stone. Free them first.", C(220, 210, 255))
				return
			end
			local mask = player:GetAttribute("Wards") or 0
			if bit(mask, i) then
				Net.notify(player, "This one already burns.", C(255, 214, 140))
				return
			end
			mask = mask + 2 ^ (i - 1)
			player:SetAttribute("Wards", mask)
			Net.get("FX"):FireClient(player, "burst", w.stone.Position, 12, C(255, 224, 140), "light")
			local n = count(mask)
			Net.notify(player, "Ward " .. n .. " of 3 relit.", C(255, 214, 140), "banner")
			if n >= 3 then
				setChapter(player, 4, "ending")
				Ach.bump(player, "story", nil, 1)
				task.delay(14, function()
					Net.notify(player, "Something tears open behind Crown Hollow. The Rift.", C(200, 140, 255), "banner2")
				end)
			end
		end)
	end
end

-- the King falls: everyone who helped moves on
function Story.kingFallen(position)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = Util.alive(player)
		if root and (root.Position - position).Magnitude < 200 then
			setChapter(player, 3, "kingDone")
			Ach.bump(player, "king", nil, 1)
		end
	end
end

-- a Warden is freed: everyone nearby may now relight its stone
function Story.wardenFreed(def, position)
	local index
	for i, g in ipairs(Config.Guardians) do
		if g.id == def.id then
			index = i
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local root = Util.alive(player)
		if root and index and (root.Position - position).Magnitude < 260 then
			if def.ward then
				-- one of the three Wardens: its ward stone can be relit now
				local mask = player:GetAttribute("Wardens") or 0
				if not bit(mask, def.ward) then
					player:SetAttribute("Wardens", mask + 2 ^ (def.ward - 1))
					Net.notify(player, def.name .. " is free", def.color, "banner")
					Net.notify(player, "The wildness goes out of them like a held breath. Their ward stone can be relit.", C(242, 230, 202), "banner2")
					require(script.Parent.Rest).refill(player)
					Ach.bump(player, "warden")
					Ach.bump(player, "guard")
				end
			else
				-- a guardian of the far lands
				local mask = player:GetAttribute("Guardians") or 0
				if not bit(mask, index) then
					player:SetAttribute("Guardians", mask + 2 ^ (index - 1))
					require(script.Parent.Rest).refill(player)
					Ach.bump(player, "guard")
				end
				Net.notify(player, def.name .. " is defeated", def.color, "banner")
				Net.notify(player, def.title .. ". The land is quiet again, for now.", C(242, 230, 202), "banner2")
			end
		end
	end
end

-- every kill and cleared camp counts: for jobs, and toward achievements
function Story.onKill(player, kind)
	if not player or not player.Parent then
		return
	end
	Quests.onKill(player, kind)
	Ach.bump(player, "kills")
end

function Story.onCamp(player, kind)
	Quests.onCamp(player, kind)
	Ach.bump(player, "camps")
end

return Story
