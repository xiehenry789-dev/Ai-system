-- Keeping the game smooth on slower computers. Low graphics turns on by itself when Roblox's
-- graphics quality is set low, or when the frame rate stays under 40 for a while; P switches it by
-- hand. In low graphics: no depth of field, bloom or sun rays, no shadows, no grass, fewer
-- particles and less debris in spells, thinner weather, scenery built less far out, and
-- monsters only animated when they are close.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Perf = { low = false, manual = false, fps = 60 }
local saved = {}

local function apply()
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") or e:IsA("BloomEffect") then
			if saved[e] == nil then
				saved[e] = e.Enabled
			end
			e.Enabled = (not Perf.low) and saved[e]
		end
	end
	if saved.shadows == nil then
		saved.shadows = Lighting.GlobalShadows
	end
	Lighting.GlobalShadows = (not Perf.low) and saved.shadows
	pcall(function()
		workspace.Terrain.Decoration = not Perf.low
	end)
end

function Perf.set(low, manual)
	if manual then
		Perf.manual = true
	end
	if Perf.low == low then
		return
	end
	Perf.low = low
	apply()
	if Perf.changed then
		Perf.changed(low)
	end
end

function Perf.start(HUD)
	-- Roblox's own graphics setting: the lower notches mean a slower machine
	pcall(function()
		local q = UserSettings():GetService("UserGameSettings").SavedQualityLevel
		if q ~= Enum.SavedQualitySetting.Automatic and q.Value <= 3 then
			Perf.set(true)
		end
	end)
	Perf.changed = function(low)
		if HUD then
			HUD.message(low and "Low graphics on (P to switch)" or "Low graphics off (P to switch)", Color3.fromRGB(200, 220, 255))
		end
	end
	-- watch the frame rate: a few seconds under 40 and it eases off
	local frames, t0, slow = 0, os.clock(), 0
	RunService.RenderStepped:Connect(function()
		frames = frames + 1
		local t = os.clock()
		if t - t0 >= 1 then
			Perf.fps = frames / (t - t0)
			frames, t0 = 0, t
			if not Perf.manual and not Perf.low then
				slow = Perf.fps < 40 and slow + 1 or math.max(0, slow - 1)
				if slow >= 6 then
					Perf.set(true)
				end
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.P then
			Perf.set(not Perf.low, true)
		end
	end)
end

return Perf
