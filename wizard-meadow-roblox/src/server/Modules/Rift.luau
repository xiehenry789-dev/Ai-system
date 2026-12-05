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
local Rift = { running = false }
local C = Color3.fromRGB
local M = Enum.Material
local POOL = { "slime", "wolf", "spider", "wisp", "archer", "skeleton", "ghost", "stalker", "crab", "mirebeetle", "gravebat", "brute", "golem", "bog", "junglespider" }

local function near(center, r)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local root = Util.alive(p)
		if root and (root.Position - center).Magnitude < r then
			out[#out + 1] = p
		end
	end
	return out
end

local function run(center)
	Rift.running = true
	local wave = 0
	while true do
		wave = wave + 1
		local players = near(center, 130)
		if #players == 0 then
			break
		end
		for _, p in ipairs(players) do
			Net.notify(p, "Wave " .. wave, C(200, 140, 255), "banner")
		end
		ReplicatedStorage:SetAttribute("RiftWave", wave)
		-- more of them, and tougher kinds, as the waves go on
		local list = {}
		local count = math.min(24, 3 + wave * 2)
		-- the waves match the strongest wizard there, and climb past them
		local top = 1
		for _, p in ipairs(players) do
			top = math.max(top, p:GetAttribute("Level") or 1)
		end
		local level = math.max(20, top - 8 + wave * 4)
		for k = 1, count do
			local top = math.min(#POOL, 4 + wave)
			local kind = POOL[math.random(1, top)]
			local a = k / count * math.pi * 2
			list[#list + 1] = Enemies.spawn(kind, Ground.at(center + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)), center, nil, level)
		end
		for _, e in ipairs(list) do
			e.aggroOn = players[1]
		end
		-- wait for the wave to fall, or for everyone to leave
		while true do
			task.wait(1)
			local alive = 0
			for _, e in ipairs(list) do
				if not e.dead then
					alive = alive + 1
				end
			end
			if alive == 0 or #near(center, 130) == 0 then
				break
			end
		end
		if #near(center, 130) == 0 then
			for _, e in ipairs(list) do
				if not e.dead then
					-- gone, not killed: nobody is paid for them
					e.dead = true
					Enemies.all[e.model] = nil
					e.model:Destroy()
				end
			end
			break
		end
		-- everyone who stood their ground is rewarded
		local Progress = require(script.Parent.Progress)
		for _, p in ipairs(near(center, 130)) do
			Progress.addGold(p, 10 * wave)
			Magic.give(p, "dust", wave)
			if wave % 5 == 0 then
				Magic.give(p, "r" .. (require(ReplicatedStorage.Shared.Spellbook).SchoolOrder)[math.random(1, 10)], 1)
			end
			Ach.bump(p, "rift", nil, wave)
		end
		task.wait(5)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if (p:GetAttribute("Chapter") or 1) >= 4 then
			Net.notify(p, "The Rift closes. You held it for " .. (wave - 1) .. " waves.", C(200, 140, 255), "banner2")
		end
	end
	ReplicatedStorage:SetAttribute("RiftWave", 0)
	Rift.running = false
end

function Rift.build()
	local center = Config.Places.rift
	local f = Util.folder("Rift", workspace)
	-- a ring of dark stones round a purple tear standing on end
	for k = 1, 12 do
		local a = k / 12 * math.pi * 2
		local h = 6 + (k % 3) * 3
		local base = Ground.at(center + Vector3.new(math.cos(a) * 40, 0, math.sin(a) * 40))
		Util.part({ Size = Vector3.new(3, h, 3), CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.5, 0)) * CFrame.Angles(0, a, 0.15),
			Material = M.Basalt, Color = C(40, 30, 50), Parent = f })
	end
	local tear = Util.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 24, 24), CFrame = CFrame.new(center + Vector3.new(0, 14, -20)) * CFrame.Angles(0, math.pi / 2, 0),
		Material = M.Neon, Color = C(150, 80, 255), Transparency = 0.25, CanCollide = false, Parent = f })
	local light = Instance.new("PointLight")
	light.Color = C(170, 110, 255)
	light.Range = 60
	light.Brightness = 3
	light.Parent = tear
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(C(200, 140, 255), C(80, 40, 160))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(1, 0)
	pe.Speed = NumberRange.new(4, 10)
	pe.Rate = 40
	pe.Lifetime = NumberRange.new(1, 2)
	pe.Parent = tear
	Util.prompt(tear, "Enter the Rift", "The Rift", 1, 30).Triggered:Connect(function(player)
		if (player:GetAttribute("Chapter") or 1) < 4 then
			Net.notify(player, "Sealed. Something holds it shut. Finish what the wards began.", C(220, 210, 255))
			return
		end
		if Rift.running then
			Net.notify(player, "The Rift is already open. Hold the ring!", C(200, 140, 255))
			return
		end
		task.spawn(run, center)
	end)
end

return Rift
