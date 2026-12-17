-- A village: houses round a square, villagers, an elder with jobs, a merchant at a stall,
-- lanterns and a signpost. Also the merchant's shop and drinking potions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Houses = require(script.Parent.Houses)
local NPC = require(script.Parent.NPC)
local Magic = require(script.Parent.Magic)
local Quests = require(script.Parent.Quests)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Book = require(ReplicatedStorage.Shared:WaitForChild("Spellbook"))

local Village = {}
local C = Color3.fromRGB

-- who each player is trading with, and where: Buy only works there, from that village's goods
local trading = {}
local function openShop(player, village)
	local root = Util.alive(player)
	trading[player] = { village = village, at = root and root.Position, t = os.clock() }
	local items = {}
	for _, list in ipairs({ Config.Shop.common, Config.Shop[village] or {} }) do
		for _, s in ipairs(list) do
			local it = Book.Items[s.id]
			items[#items + 1] = { id = s.id, price = s.price, name = it and it.name or s.id, color = it and it.color or C(232, 220, 192) }
		end
	end
	Net.get("Shop"):FireClient(player, { village = village, items = items })
end

Village.openShop = openShop

-- the house model of the browser game's that is closest in size to one of its houses
local function closestModel(Wd, Dd)
	local Models = require(ReplicatedStorage.Shared:WaitForChild("Models"))
	local best, bd = nil, math.huge
	for name, meta in pairs(Models.Houses or {}) do
		local d = math.abs(meta.W - Wd) + math.abs(meta.D - Dd)
		if d < bd then
			best, bd = name, d
		end
	end
	return best
end

-- build a village where the browser game has it: its own houses, villagers, and (in the two
-- villages with jobs) an elder; every village has a merchant
function Village.build(name, center, opts)
	opts = opts or {}
	local folder = Util.folder(name, workspace)
	local W = Config.World
	local r = opts.radius or 80
	local count = 0
	for _, h in ipairs(W.houses) do
		local d = Vector3.new(h.pos.X - center.X, 0, h.pos.Z - center.Z).Magnitude
		if d < r and not h.used then
			h.used = true
			count = count + 1
			Houses.build(CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0), folder, { model = closestModel(h.W, h.D) })
		end
	end
	for _ = 1, opts.villagers or math.max(2, count) do
		NPC.villager(center, 30)
	end
	if Config.Elders[name] then
		NPC.standing(center + Vector3.new(14, 0, -10), center, Config.Elders[name].name, "Elder", "Talk", function(player)
			Quests.open(player, name)
		end)
	end
	local stallPos = center + Vector3.new(-16, 0, 14)
	NPC.standing(stallPos, center, "Merchant", "Merchant", "Trade", function(player)
		openShop(player, name)
	end)
end

function Village.start()
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		trading[p] = nil
	end)
	Net.get("Buy").OnServerInvoke = function(player, id)
		local tr = trading[player]
		local root = Util.alive(player)
		if not tr or not root or not tr.at or (root.Position - tr.at).Magnitude > 30 or os.clock() - tr.t > 600 then
			return false, "Find a merchant first."
		end
		if tr.last and os.clock() - tr.last < 0.15 then
			return false, "One at a time."
		end
		tr.last = os.clock()
		local price
		for _, list in ipairs({ Config.Shop.common, Config.Shop[tr.village] or {} }) do
			for _, s in ipairs(list) do
				if s.id == id then
					price = s.price
				end
			end
		end
		local gold = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
		if not price or not gold then
			return false, "Not for sale."
		end
		if gold.Value < price then
			return false, "Not enough gold."
		end
		gold.Value = gold.Value - price
		Magic.give(player, id, 1)
		return true, "Bought " .. ((Book.Items[id] and Book.Items[id].name) or id) .. "."
	end
	-- H drinks a potion: a big one if you are badly hurt and have one
	Net.get("UsePotion").OnServerEvent:Connect(function(player, choice)
		local st = Magic.state[player]
		local _, hum = Util.alive(player)
		if not st or not hum or hum.Health >= hum.MaxHealth then
			return
		end
		local hurt = 1 - hum.Health / hum.MaxHealth
		local id = ((hurt > 0.6 and (st.inv.bigpotion or 0) > 0) or (st.inv.potion or 0) <= 0) and "bigpotion" or "potion"
		if choice == "potion" or choice == "bigpotion" then id = choice end
		if (st.inv[id] or 0) <= 0 then
			Net.notify(player, "No potions left. Merchants sell them.", C(240, 160, 130))
			return
		end
		st.inv[id] = st.inv[id] - 1
		hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * (id == "bigpotion" and 1 or 0.6))
		Net.notify(player, "You drink a " .. (id == "bigpotion" and "Greater Potion" or "Health Potion") .. ".", C(255, 140, 140))
		Magic.push(player)
	end)
end

return Village
