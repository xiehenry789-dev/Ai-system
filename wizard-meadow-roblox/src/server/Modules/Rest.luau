-- The rhythm of the wilds: rest at a waystone (or a site's resting fire) to heal, refill your
-- flasks and make it the place you rise again; dodge-roll through blows (a short moment where
-- nothing touches you) at the cost of stamina; drink a flask with R. When you fall, the gold you
-- carried stays where you fell, glowing; reach it to take it back. Fall again first and it is lost.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Ground = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ground"))
local W = require(ReplicatedStorage.Shared:WaitForChild("WorldData"))

local Rest = { sites = {} }
local C = Color3.fromRGB
local M = Enum.Material

local STAMINA, DODGE_COST, FLASK_HEAL = 100, 24, 0.5
local SAFE = 0.4 -- seconds a roll keeps you safe

-- every place you can rest: the waystones first, then the fires the ruins add (Rest.addSite)
function Rest.addSite(name, pos)
	table.insert(Rest.sites, { name = name, pos = pos })
	return #Rest.sites
end

local function bits(mask)
	local n = 0
	mask = mask or 0
	while mask > 0 do
		n = n + mask % 2
		mask = math.floor(mask / 2)
	end
	return n
end

-- three flasks to start; one more for every two land guardians and every great foe you fell
function Rest.flaskMax(player)
	return math.min(12, 3 + math.floor((bits(player:GetAttribute("Guardians")) + bits(player:GetAttribute("Wardens"))) / 2) + bits(player:GetAttribute("Foes")))
end

function Rest.refill(player)
	player:SetAttribute("FlaskMax", Rest.flaskMax(player))
	player:SetAttribute("Flasks", Rest.flaskMax(player))
end

function Rest.rest(player, i)
	local site = Rest.sites[i]
	local _, hum = Util.alive(player)
	if not site or not hum then
		return
	end
	hum.Health = hum.MaxHealth
	Rest.refill(player)
	player:SetAttribute("Stamina", STAMINA)
	player:SetAttribute("RestAt", i)
	player:SetAttribute("RestName", site.name)
	Net.get("Act"):FireClient(player, "rest", site.name)
	if Rest.onRest then
		Rest.onRest(player, i)
	end
end

-- ── the gold you drop when you fall ──
local stains = {}
function Rest.clearStain(player)
	local s = stains[player]
	stains[player] = nil
	player:SetAttribute("StainGold", 0)
	if s and s.part.Parent then
		s.part:Destroy()
	end
end
local clearStain = Rest.clearStain

local function dropStain(player, pos)
	local gold = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
	if stains[player] then
		Net.notify(player, "The gold you left behind is gone.", C(200, 120, 110))
		clearStain(player)
	end
	if not gold or gold.Value <= 0 then
		return
	end
	local amount = gold.Value
	gold.Value = 0
	player:SetAttribute("StainGold", amount)
	local at = Ground.at(pos)
	if pos.Y > at.Y and pos.Y - at.Y < 40 then
		at = pos
	end
	local f = Util.folder("Fallen", workspace)
	local part = Util.part({ Name = player.Name .. "'s gold", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 5, 5), CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = M.Neon, Color = C(255, 190, 80), Transparency = 0.35, CanCollide = false, CanQuery = true, Parent = f })
	local light = Instance.new("PointLight")
	light.Color = C(255, 180, 70)
	light.Range = 14
	light.Brightness = 2
	light.Parent = part
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(C(255, 210, 120))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Lifetime = NumberRange.new(1, 2)
	sparks.Rate = 14
	sparks.Speed = NumberRange.new(2, 5)
	sparks.SpreadAngle = Vector2.new(25, 25)
	sparks.Acceleration = Vector3.new(0, 2, 0)
	sparks.Parent = part
	local prompt = Util.prompt(part, "Take back", amount .. " gold", 0.4, 12)
	prompt.Triggered:Connect(function(who)
		if who ~= player or stains[player] == nil or stains[player].part ~= part then
			return
		end
		local g = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
		if g then
			g.Value = g.Value + amount
		end
		clearStain(player)
		Net.notify(player, "Gold recovered: " .. amount, C(255, 210, 120), "banner2")
	end)
	stains[player] = { part = part, amount = amount }
end

-- ── the roll and the flask ──
-- Called after loading the save and choosing Continue, and on subsequent respawns.
function Rest.arrive(player, char)
	Rest.refill(player)
	local name = player:GetAttribute("RestName")
	local site = Rest.sites[player:GetAttribute("RestAt") or 0]
	if name then
		site = nil
		for k, s in ipairs(Rest.sites) do
			if s.name == name then
				site = s
				player:SetAttribute("RestAt", k)
				break
			end
		end
		if not site then
			player:SetAttribute("RestAt", nil)
			player:SetAttribute("RestName", nil)
		end
	end
	if site then
		local ri=Ground.realmAt(site.pos.X,site.pos.Z)
		if ri and not require(ReplicatedStorage.Shared.Atlas).open(player,ri) then
			player:SetAttribute("RestAt",nil)
			player:SetAttribute("RestName",nil)
			site=nil
		end
	end
	if not char or not site then
		return
	end
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if root then
		local to = Ground.at(site.pos + Vector3.new(5, 0, 5)) + Vector3.new(0, 5, 0)
		Util.travel(player, root, to, nil, 240)
	end
end

function Rest.start()
	for i, w in ipairs(W.ways) do
		Rest.sites[i] = { name = w.name ~= "" and w.name or "Waystone", pos = w.pos }
	end
	local nextRoll, nextFlask, lastUse = {}, {}, {}
	Net.get("Act").OnServerEvent:Connect(function(player, what)
		local now = os.clock()
		local _, hum = Util.alive(player)
		if not hum then
			return
		end
		if what == "dodge" then
			if now < (nextRoll[player] or 0) then
				return
			end
			local st = player:GetAttribute("Stamina") or STAMINA
			if st < DODGE_COST then
				return
			end
			nextRoll[player] = now + 0.5
			lastUse[player] = now
			player:SetAttribute("Stamina", st - DODGE_COST)
			Util.safeUntil[player] = now + SAFE
		elseif what == "flask" then
			if now < (nextFlask[player] or 0) then
				return
			end
			local n = player:GetAttribute("Flasks") or 0
			nextFlask[player] = now + 0.4
			if n <= 0 then
				Net.notify(player, "Your flasks are empty. Rest at a waystone to refill them.", C(240, 160, 130))
				return
			end
			if hum.Health >= hum.MaxHealth then
				return
			end
			nextFlask[player] = now + 1.1
			player:SetAttribute("Flasks", n - 1)
			hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * FLASK_HEAL)
			Net.get("FX"):FireAllClients("flask", player.Character)
		end
	end)
	-- stamina comes back once you stop spending it
	task.spawn(function()
		while true do
			task.wait(0.1)
			local now = os.clock()
			for _, p in ipairs(Players:GetPlayers()) do
				local st = p:GetAttribute("Stamina") or STAMINA
				if st < STAMINA and now - (lastUse[p] or 0) > 0.6 then
					p:SetAttribute("Stamina", math.min(STAMINA, st + 4.5))
				end
			end
		end
	end)
	local function joined(player)
		player:SetAttribute("Stamina", STAMINA)
		Rest.refill(player)
		-- (rising again refills your flasks, as resting does: falling already costs you your gold)
		local function spawned(char)
			player:SetAttribute("Travelling", nil)
			Rest.refill(player)
			player:SetAttribute("Stamina", STAMINA)
			local hum = char:WaitForChild("Humanoid", 10)
			if hum then
				hum.Died:Connect(function()
					local root = char:FindFirstChild("HumanoidRootPart")
					if root then
						if player:GetAttribute("Playing") then
							dropStain(player, root.Position)
						end
					end
					Net.get("Act"):FireClient(player, "fallen", stains[player] and stains[player].amount or 0)
				end)
			end
			if player:GetAttribute("Playing") then
				Rest.arrive(player, char)
			end
		end
		player.CharacterAdded:Connect(spawned)
		if player.Character then
			task.spawn(spawned, player.Character)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in ipairs(Players:GetPlayers()) do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		-- the gold on the ground is kept in the save (Progress adds StainGold back), so leaving
		-- never costs it; only the glow goes
		local s = stains[p]
		stains[p] = nil
		if s and s.part.Parent then
			s.part:Destroy()
		end
		nextRoll[p], nextFlask[p], lastUse[p] = nil, nil, nil
	end)
end

return Rest
