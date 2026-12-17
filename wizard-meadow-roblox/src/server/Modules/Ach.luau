-- Achievements, from the browser game's list (Shared/Content). Stats live in each player's
-- Grimoire state (Magic), so they are saved with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(script.Parent.Net)
local Magic = require(script.Parent.Magic)
local Content = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Content"))

local Ach = {}
local C = Color3.fromRGB

local function check(player)
	local st = Magic.state[player]
	if not st then
		return
	end
	local stats = st.stats
	local level = player:GetAttribute("Level") or 1
	local gold = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
	local learned = 0
	for _, r in ipairs(st.rank) do
		if r > 0 then
			learned = learned + 1
		end
	end
	local value = {
		kills = stats.kills, level = level, spells = learned, chests = stats.chests, gold = gold and gold.Value or 0, camps = stats.camps,
		guard = stats.guard, warden = stats.warden, foe = stats.foe, king = stats.king, rift = stats.rift, story = stats.story, lore = #st.lore, quests = stats.quests, flowers = stats.flowers,
	}
	local got = {}
	for _, id in ipairs(st.ach) do
		got[id] = true
	end
	local changed = false
	for _, a in ipairs(Content.Achievements) do
		if not got[a.id] and (value[a.stat] or 0) >= a.n then
			got[a.id] = true
			table.insert(st.ach, a.id)
			changed = true
			Net.notify(player, "Achievement: " .. a.name, C(235, 196, 110), "banner")
			Net.notify(player, a.desc, C(242, 230, 202), "banner2")
		end
	end
	if changed then
		Magic.push(player)
	end
end

-- add to a stat (or raise it to at least `atLeast`), then see if anything unlocked
function Ach.bump(player, stat, n, atLeast)
	local st = Magic.state[player]
	if not st then
		return
	end
	if atLeast then
		st.stats[stat] = math.max(st.stats[stat] or 0, atLeast)
	else
		st.stats[stat] = (st.stats[stat] or 0) + (n or 1)
	end
	if stat=="quests" then player:SetAttribute("JobsDone", st.stats.quests) end
	if stat=="camps" then player:SetAttribute("CampsDone", st.stats.camps) end
	check(player)
end

Ach.check = check
return Ach
