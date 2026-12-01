-- A village: houses round a square, villagers, an elder with jobs, a merchant at a stall,
-- lanterns and a signpost. Also the merchant's shop and drinking potions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local World = require(script.Parent.World)
local Houses = require(script.Parent.Houses)
local NPC = require(script.Parent.NPC)
local Magic = require(script.Parent.Magic)
local Quests = require(script.Parent.Quests)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Book = require(ReplicatedStorage.Shared:WaitForChild("Spellbook"))

local Village = {}
local C = Color3.fromRGB
local M = Enum.Material

local function stall(cf, folder)
	for _, x in ipairs({ -4, 4 }) do
		for _, z in ipairs({ -2.5, 2.5 }) do
			Util.part({ Size = Vector3.new(0.5, 7, 0.5), CFrame = cf * CFrame.new(x, 3.5, z), Material = M.Wood, Color = C(100, 70, 44), Parent = folder })
		end
	end
	Util.part({ Size = Vector3.new(9, 0.6, 5.6), CFrame = cf * CFrame.new(0, 3, 0), Material = M.WoodPlanks, Color = C(150, 110, 70), Parent = folder })
	for k = 0, 4 do
		Util.part({ Size = Vector3.new(1.8, 0.3, 6.4), CFrame = cf * CFrame.new(-3.6 + k * 1.8, 7.2, 0) * CFrame.Angles(0.12, 0, 0), Material = M.Fabric, Color = k % 2 == 0 and C(190, 60, 50) or C(240, 230, 210), Parent = folder })
	end
	for k = 1, 6 do
		Util.ball((cf * CFrame.new(-3 + k, 3.6, math.random() * 2 - 1)).Position, 0.45, { Material = M.SmoothPlastic, Color = k % 2 == 0 and C(220, 60, 40) or C(240, 170, 40), Parent = folder })
	end
end

local function openShop(player, village)
	local items = {}
	for _, list in ipairs({ Config.Shop.common, Config.Shop[village] or {} }) do
		for _, s in ipairs(list) do
			local it = Book.Items[s.id]
			items[#items + 1] = { id = s.id, price = s.price, name = it and it.name or s.id, color = it and it.color or C(232, 220, 192) }
		end
	end
	Net.get("Shop"):FireClient(player, { village = village, items = items })
end

-- build a village; opts.houses (how many), opts.radius
function Village.build(name, center, opts)
	opts = opts or {}
	local folder = Util.folder(name, workspace)
	local n, r = opts.houses or 7, opts.radius or 52
	for i = 1, n do
		local a = i / n * math.pi * 2 + 0.3
		local p = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		Houses.build(CFrame.lookAt(p, Vector3.new(center.X, 0, center.Z)) * CFrame.Angles(0, math.pi, 0), folder)
	end
	for _ = 1, opts.villagers or 5 do
		NPC.villager(center, 30)
	end
	-- the elder stands by the square; the merchant keeps a stall
	local elderPos = center + Vector3.new(14, 0, -10)
	NPC.standing(elderPos, center, Config.Elders[name].name, "Elder", "Talk", function(player)
		Quests.open(player, name)
	end)
	local stallCF = CFrame.lookAt(center + Vector3.new(-20, 0, 16), center)
	stall(stallCF, folder)
	NPC.standing((stallCF * CFrame.new(0, 0, 4.5)).Position, center, "Merchant", "Merchant", "Trade", function(player)
		openShop(player, name)
	end)
	if opts.lanterns then
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			World.addLantern(center + Vector3.new(math.cos(a) * 26, 0, math.sin(a) * 26), folder)
		end
	end
end

function Village.start()
	Net.get("Buy").OnServerInvoke = function(player, id)
		local price
		for _, list in pairs(Config.Shop) do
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
	Net.get("UsePotion").OnServerEvent:Connect(function(player)
		local st = Magic.state[player]
		local _, hum = Util.alive(player)
		if not st or not hum or hum.Health >= hum.MaxHealth then
			return
		end
		local hurt = 1 - hum.Health / hum.MaxHealth
		local id = ((hurt > 0.6 and (st.inv.bigpotion or 0) > 0) or (st.inv.potion or 0) <= 0) and "bigpotion" or "potion"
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
