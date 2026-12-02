-- Crossing into a new land, as in the browser game: its name and a line about it come up on the
-- screen, and the air takes on that land's colour (snow-white haze in the tundra, red in the
-- Ember Wastes, green murk in the swamp...). Back in the meadow, the air clears again.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))

local Biomes = { current = 0 }
local player = Players.LocalPlayer
local C = Color3.fromRGB

function Biomes.start(HUD)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local base = atmo and { Color = atmo.Color, Decay = atmo.Decay, Density = atmo.Density } or nil
	local shown = {}
	task.spawn(function()
		while true do
			task.wait(0.6)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and HUD.play and HUD.play.Visible then
				local p = root.Position
				local bi, w = Ground.biome(p.X, p.Z)
				local now = (bi > 0 and w > 0.55) and bi or (w < 0.25 and 0 or Biomes.current)
				if now ~= Biomes.current then
					Biomes.current = now
					atmo = atmo or Lighting:FindFirstChildOfClass("Atmosphere")
					if now > 0 then
						local b = W.biomes[now]
						HUD.showBanner(HUD.banner, b.name, C(235, 214, 160))
						HUD.showBanner(HUD.banner2, b.sub, C(242, 230, 202))
						if not shown[now] then
							shown[now] = true
							HUD.message("You have entered " .. b.name .. ".", C(235, 214, 160))
						end
						if atmo and base then
							TweenService:Create(atmo, TweenInfo.new(3), { Color = b.fog, Decay = b.fog:Lerp(C(40, 40, 50), 0.5), Density = math.min(0.45, base.Density + 0.06) }):Play()
						end
					else
						HUD.showBanner(HUD.banner, "Meadowvale", C(235, 214, 160))
						if atmo and base then
							TweenService:Create(atmo, TweenInfo.new(3), base):Play()
						end
					end
				end
			end
		end
	end)
end

return Biomes
