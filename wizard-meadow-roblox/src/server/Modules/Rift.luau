-- The Rift: once the wards are lit, a tear opens behind Crown Hollow. Step in and the monsters of
-- Meadowvale come through in waves, each bigger than the last, until you fall or walk away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Enemies = require(script.Parent.Enemies)
local Magic = require(script.Parent.Magic)
local Ach = require(script.Parent.Ach)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Ground = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ground"))
local Run = game:GetService("RunService")
local Progress = require(script.Parent.Progress)
local Book = require(ReplicatedStorage.Shared.Spellbook)
local Rift = { running = false }
local C = Color3.fromRGB
local M = Enum.Material
local POOL = { "slime", "wolf", "spider", "wisp", "archer", "skeleton", "ghost", "stalker", "crab", "mirebeetle", "gravebat", "brute", "golem", "bog", "junglespider" }

local team, foes = {}, {}
local center = Config.Places.rift
local wave, remaining, rest, duration = 0, 0, 0, 0
local violet, mint = C(215, 176, 255), C(128, 255, 223)
local prompt, tear, light, pe
local function eligible(p)
	if not p or not team[p] or team[p].character ~= p.Character then return false end
	local root = Util.alive(p)
	return root and (root.Position - center).Magnitude <= 80
end

local function damage(p, amount)
	if not eligible(p) then return 0 end
	if amount > 0 then team[p].hit = true end
	return amount
end

local function leave(p)
	team[p] = nil
	if p.Parent then p:SetAttribute("InRift", nil) end
end

local function state(seconds)
	ReplicatedStorage:SetAttribute("RiftWave", wave)
	ReplicatedStorage:SetAttribute("RiftLeft", remaining)
	ReplicatedStorage:SetAttribute("RiftClock", math.max(0, math.ceil(seconds)))
end

local function close(reason)
	for p in pairs(team) do
		if reason and p.Parent then Net.notify(p, reason, violet, "banner2") end
		leave(p)
	end
	for _, e in ipairs(foes) do
		if not e.dead then
			e.dead = true
			Enemies.all[e.model] = nil
			e.model:Destroy()
		end
	end
	foes, wave, remaining, rest, duration = {}, 0, 0, 0, 0
	Rift.running = false
	prompt.ActionText, tear.Color, pe.Rate, light.Brightness = "Enter the Rift", C(150,80,255), 40, 3
	ReplicatedStorage:SetAttribute("RiftMode", nil)
	state(0)
end

local function summon()
	wave = wave + 1
	local strongest, count, target = 1, 0, nil
	for p, entry in pairs(team) do
		strongest = math.max(strongest, p:GetAttribute("Level") or 1)
		count, target, entry.hit = count + 1, p, false
	end
	local level = math.max(20, strongest - 8 + 4 * wave)
	local elite = wave % 5 == 0
	local mode = elite and "Titan" or wave % 3 == 2 and "Volley" or wave % 3 == 0 and "Rush" or "Swarm"
	ReplicatedStorage:SetAttribute("RiftMode", mode)
	remaining = math.min(24, 3 + 2 * wave + math.min(6, 2 * (count - 1)))
	duration, rest, foes = 120, 0, {}
	tear.Color, pe.Rate, light.Brightness = elite and C(255,140,76) or C(179,88,255), 65, 5
	state(duration)
	for k = 1, remaining do
		local kind = POOL[math.random(1, math.min(#POOL, 4 + wave))]
		if mode == "Volley" and k % 2 == 1 then kind = "archer" end
		if mode == "Rush" and k % 2 == 0 then kind = "wolf" end
		local titan = elite and k == 1
		if titan then kind = "golem" end
		local a = k / remaining * math.pi * 2
		local r = mode == "Volley" and 36 or 28
		local site = Ground.at(center + Vector3.new(math.cos(a)*r, 0, math.sin(a)*r))
		local e = Enemies.spawn(kind, site, center, nil, level)
		table.insert(foes,e)
		e.eligible, e.filterDamage, e.aggroOn = eligible, damage, target
		e.model:SetAttribute("Rift", true)
		if titan then
			e.model:SetAttribute("Titan",true)
			e.hum.MaxHealth = e.hum.MaxHealth * 2.5
			e.hum.Health = e.hum.MaxHealth
			local halo = Instance.new("Highlight")
			halo.FillColor, halo.OutlineColor = C(255, 137, 44), C(255, 216, 112)
			halo.FillTransparency, halo.Parent = 0.62, e.model
		end
	end
	for p in pairs(team) do
		Net.notify(p, "Wave " .. wave .. "   /   " .. mode, violet, "banner")
	end
end

local function cleared()
	foes, rest = {}, 5
	tear.Color, pe.Rate, light.Brightness = mint, 25, 3
	state(rest)
	for p, entry in pairs(team) do
		local _, hum = Util.alive(p)
		if entry.hit and hum then
			local best = p:GetAttribute("RiftBest") or 0
			Progress.addGold(p, 10 * wave)
			Ach.bump(p, "rift", nil, wave)
			p:SetAttribute("RiftBest", math.max(wave,best))
			Magic.give(p, "dust", wave, true)
			hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * 0.2)
			local msg = wave > best and ("New best   /   Wave " .. wave) or ("Wave " .. wave .. " cleared")
			if wave % 5 == 0 then
				Magic.give(p, "r" .. Book.SchoolOrder[math.random(1,#Book.SchoolOrder)],1)
				require(script.Parent.Rest).refill(p)
				msg = "Titan defeated   /   Rune earned and flasks refilled"
			end
			Net.notify(p, msg, mint, "banner2")
		else
			Net.notify(p, "Damage a creature next wave to earn rewards.", violet, "banner2")
		end
	end
end

local function tick(dt)
	for p in pairs(team) do
		if not eligible(p) then
			leave(p)
			if p.Parent then Net.notify(p, "Left the Rift. Best wave " .. (p:GetAttribute("RiftBest") or 0), violet) end
		end
	end
	if not next(team) then
		close()
		return
	end
	if remaining == 0 then
		rest = rest - dt
		if rest <= 0 then summon() else state(rest) end
		return
	end
	duration = duration - dt
	remaining = 0
	for _, e in ipairs(foes) do
		if not e.dead then
			remaining = remaining + 1
		elseif not e.lastHit then
			close("A creature was lost. The Rift reset. Try again.")
			return
		end
	end
	if remaining == 0 then
		cleared()
	elseif duration <= 0 then
		close("Time ran out. Return to the tear to try again.")
	else
		state(duration)
	end
end

function Rift.build()
	local f = Util.folder("Rift", workspace)
	-- a ring of dark stones round a purple tear standing on end
	for k = 1, 12 do
		local a = k / 12 * math.pi * 2
		local h = 6 + (k % 3) * 3
		local base = Ground.at(center + Vector3.new(math.cos(a) * 40, 0, math.sin(a) * 40))
		Util.part({ Size = Vector3.new(3, h, 3), CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.5, 0)) * CFrame.Angles(0, a, 0.15),
			Material = M.Basalt, Color = C(40, 30, 50), Parent = f })
	end
	tear = Util.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 24, 24), CFrame = CFrame.new(center + Vector3.new(0, 14, -20)) * CFrame.Angles(0, math.pi / 2, 0),
		Material = M.Neon, Color = C(150, 80, 255), Transparency = 0.25, CanCollide = false, Parent = f })
	light = Instance.new("PointLight")
	light.Color = C(170, 110, 255)
	light.Range = 60
	light.Brightness = 3
	light.Parent = tear
	pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(C(200, 140, 255), C(80, 40, 160))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(1, 0)
	pe.Speed = NumberRange.new(4, 10)
	pe.Rate = 40
	pe.Lifetime = NumberRange.new(1, 2)
	pe.Parent = tear
	tear.Name = "Tear"
	prompt = Util.prompt(tear, "Enter the Rift", "The Rift", 0.65, 30)
	prompt.Triggered:Connect(function(p)
		local root = Util.alive(p)
		if not root or (root.Position - tear.Position).Magnitude > 32 or team[p] then return end
		if (p:GetAttribute("Chapter") or 1) < 4 then
			Net.notify(p, "Sealed. Relight all three ward stones first.", violet)
			return
		end
		team[p] = { character = p.Character, hit = false }
		p:SetAttribute("InRift", true)
		if not Rift.running then
			Rift.running, rest = true, 3
			prompt.ActionText = "Join the Rift"
			state(rest)
		end
		Net.notify(p, "Stay within 80 studs. Hit a creature each wave.", mint, "banner2")
	end)
	Players.PlayerRemoving:Connect(leave)
	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		if not Rift.running then return end
		elapsed = elapsed + dt
		if elapsed < 0.2 then return end
		local ok, err = pcall(tick, elapsed)
		elapsed = 0
		if not ok then
			warn("[Wizard Meadow] Rift " .. tostring(err))
			close("The Rift closed. You can enter again.")
		end
	end)
end

return Rift
