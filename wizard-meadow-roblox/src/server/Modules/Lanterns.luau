-- Pip's first lesson. Only a server-simulated Fireball can light a lantern.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Magic = require(script.Parent.Magic)
local Progress = require(script.Parent.Progress)
local Net = require(script.Parent.Net)
local Util = require(script.Parent.Util)
local Lanterns = {}
local C = Color3.fromRGB
local gold, bronze = C(250, 198, 96), C(136, 84, 39)
local function piece(parent, size, cf, color, material)
	return Util.part({ Size = size, CFrame = cf, Material = material, Color = color,
		CanCollide = false, CanTouch = false, CanQuery = false, Parent = parent })
end

function Lanterns.build()
	local folder = Util.folder("StarLanterns", workspace)
	for i, pos in ipairs(Config.Beacons) do
		local model = Instance.new("Model")
		model.Name = "Lantern" .. i
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		model:SetAttribute("Index", i)
		local face = Vector3.new(Config.Places.start.X, pos.Y, Config.Places.start.Z)
		local cf = CFrame.lookAt(pos, face)
		for n = 1, 2 do
			local base = piece(model, Vector3.new(0.4, 4.6 - n, 4.6 - n),
				cf * CFrame.new(0, -pos.Y + 0.4 * n - 0.22, 0) * CFrame.Angles(0, 0, math.pi / 2), n == 1 and bronze or gold, Enum.Material.Metal)
			base.Shape = Enum.PartType.Cylinder
		end
		for n = 0, 7 do
			local rot = cf * CFrame.Angles(0, 0, n * math.pi / 4)
			piece(model, Vector3.new(1.9, 0.14, 0.22), rot * CFrame.new(0, 2.25, 0), gold, Enum.Material.Metal)
			if n % 2 == 0 then
				piece(model, Vector3.new(0.55, 0.55, 0.55), rot * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.pi / 4), gold, Enum.Material.Neon)
			end
		end
		local gem = piece(model, Vector3.new(2.05, 2.05, 2.05), cf * CFrame.Angles(0, 0, math.pi / 4) * CFrame.Angles(0, math.pi / 4, 0), C(235, 134, 60), Enum.Material.Neon)
		gem.Name = "Heart"
		gem.Transparency = 0.24
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = gold, 12, 1.6
		light.Parent = gem
		local flecks = Instance.new("ParticleEmitter")
		flecks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		flecks.Color, flecks.LightEmission = ColorSequence.new(gold), 1
		flecks.Rate, flecks.Lifetime, flecks.Speed = 7, NumberRange.new(1, 1.6), NumberRange.new(1, 2.5)
		flecks.Size, flecks.SpreadAngle = NumberSequence.new(0.42, 0), Vector2.new(38, 38)
		flecks.Parent = gem
		model.Parent = folder
	end
end

function Lanterns.impact(player, point)
	if not player.Parent or not player:GetAttribute("Playing") then
		return
	end
	local mask = player:GetAttribute("Beacons") or 0
	local st = Magic.state[player]
	if not st or mask == 7 then
		return
	end
	for i, pos in ipairs(Config.Beacons) do
		local weight = 2 ^ (i - 1)
		if math.floor(mask / weight) % 2 == 0 and (pos - point).Magnitude < 8 then
			mask = mask + weight
			player:SetAttribute("Beacons", mask)
			Net.get("FX"):FireClient(player, "ring", pos, 6, gold, "light")
			Progress.addXP(player, 24)
			if mask == 7 then
				local idx = Config.IceSpell
				local learned = st.rank[idx] == 0 and not (st.study and st.study.i == idx)
				if learned then
					st.rank[idx] = 1
					for k = 1, 5 do
						if st.equip[k] == 0 then
							st.equip[k] = idx
							break
						end
					end
				end
				Magic.give(player, "sunleaf", 2, true)
				Progress.addGold(player, 25)
				Net.notify(player, learned and "Ice Shards learned" or "The lanterns awaken", C(163, 230, 255), "banner")
				Net.notify(player, "Freeze a slime, then hit it with Fireball to shatter the ice.", C(255, 237, 200), "banner2")
			end
			return
		end
	end
end

-- Evaluate a whole step so low frame rates cannot skip a target.
function Lanterns.trace(player, origin, step)
	local mask = player:GetAttribute("Beacons") or 0
	if mask == 7 or step.Magnitude < 0.001 then
		return nil
	end
	local best
	for i, p in ipairs(Config.Beacons) do
		if math.floor(mask / 2 ^ (i - 1)) % 2 == 0 then
			local t = math.clamp((p - origin):Dot(step) / step:Dot(step), 0, 1)
			local at = origin + step * t
			if (p - at).Magnitude < 3.4 and (not best or t < best) then
				best = t
			end
		end
	end
	return best
end

return Lanterns
