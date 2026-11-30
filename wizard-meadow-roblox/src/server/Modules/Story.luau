-- The story, one chapter at a time, for each player.
local Players = game:GetService("Players")
local Net = require(script.Parent.Net)
local Util = require(script.Parent.Util)
local World = require(script.Parent.World)
local Progress = require(script.Parent.Progress)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Story = {}
local C = Color3.fromRGB

local function setChapter(player, n, event)
	if (player:GetAttribute("Chapter") or 1) >= n then
		return
	end
	player:SetAttribute("Chapter", n)
	Net.get("Story"):FireClient(player, n, event)
end

function Story.start()
	-- when you first arrive, the opening plays once
	local function intro(player)
		player:WaitForChild("leaderstats")
		if not player:GetAttribute("SeenIntro") then
			player:SetAttribute("SeenIntro", true)
			task.wait(2)
			Net.get("Story"):FireClient(player, 1, "waking")
		end
	end
	local function joined(player)
		player.CharacterAdded:Connect(function()
			intro(player)
		end)
		if player.Character then
			task.spawn(intro, player)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in ipairs(Players:GetPlayers()) do
		joined(p)
	end
	-- chapter 1 ends at level 3
	Progress.onLevel = function(player, level)
		if level >= 3 then
			setChapter(player, 2, "hollow")
		end
	end
	-- the ward stones: hold E to relight them once the King has fallen
	for i, w in ipairs(World.wardParts) do
		local prompt = Util.prompt(w.stone, "Relight the ward", "Ward stone", 2.5, 12)
		prompt.Triggered:Connect(function(player)
			if (player:GetAttribute("Chapter") or 1) < 3 then
				Net.notify(player, "The stone is cold. Something else has to fall first.", C(220, 210, 255))
				return
			end
			local mask = player:GetAttribute("Wards") or 0
			local bit = 2 ^ (i - 1)
			if math.floor(mask / bit) % 2 == 1 then
				Net.notify(player, "This one already burns.", C(255, 214, 140))
				return
			end
			mask = mask + bit
			player:SetAttribute("Wards", mask)
			World.lightWard(i)
			local n = 0
			for k = 0, 2 do
				if math.floor(mask / 2 ^ k) % 2 == 1 then
					n = n + 1
				end
			end
			Net.notify(player, "Ward " .. n .. " of 3 relit.", C(255, 214, 140), "banner")
			if n >= 3 then
				setChapter(player, 4, "ending")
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
		end
	end
end

return Story
