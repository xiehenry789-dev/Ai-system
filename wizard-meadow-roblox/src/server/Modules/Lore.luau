-- The hidden story: notes and letters from the browser game, lying where they belong in Meadowvale.
-- Each glows faintly; read one to keep it in the Journal at the back of your Grimoire.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Magic = require(script.Parent.Magic)
local Ach = require(script.Parent.Ach)
local Content = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Content"))
local Config = require(ReplicatedStorage.Shared:WaitForChild("Config"))

local Ground = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ground"))
local Lore = {}
local C = Color3.fromRGB
local M = Enum.Material
local P = Config.Places

local function placeOf(key)
	local map = { tower = P.tower, village = P.village, eastmere = P.eastmere, lake = P.lake, woods = Config.World.places.dark.pos, hollow = P.hollow,
		cottage = P.cottage, ruins = P.ruins, stones = P.stones, mill = P.mill,
		ward1 = P.wards[1], ward2 = P.wards[2], ward3 = P.wards[3] }
	return map[key] or P.tower
end

-- can this player read this note yet?
local function ready(player, note)
	if note.after == "" or not note.after then
		return true
	end
	if note.after == "ending" then
		return (player:GetAttribute("Chapter") or 1) >= 4
	end
	for i, g in ipairs(Config.Guardians) do
		if g.id == note.after then
			local mask = player:GetAttribute("Wardens") or 0
			return math.floor(mask / 2 ^ (i - 1)) % 2 == 1
		end
	end
	return true
end

function Lore.build()
	local f = Util.folder("Notes", workspace)
	for _, note in ipairs(Content.Lore) do
		local o = note.offset
		local pos = Ground.at(placeOf(note.place) + Vector3.new(o[1], 0, o[3]))
		local scroll = Util.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.6, 0.6), CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, math.random() * 6, 0.2),
			Material = M.SmoothPlastic, Color = C(240, 228, 196), CanCollide = false, Parent = f })
		local glow = Instance.new("PointLight")
		glow.Color = C(255, 230, 170)
		glow.Range = 8
		glow.Brightness = 0.8
		glow.Parent = scroll
		local sparkle = Instance.new("Sparkles")
		sparkle.SparkleColor = C(255, 230, 170)
		sparkle.Parent = scroll
		Util.prompt(scroll, "Read", note.title, 0, 8).Triggered:Connect(function(player)
			if not ready(player, note) then
				Net.notify(player, "The writing is too faint to read. Not yet.", C(220, 210, 255))
				return
			end
			local st = Magic.state[player]
			if st and not table.find(st.lore, note.id) then
				table.insert(st.lore, note.id)
				Net.notify(player, "A piece of the hidden story. It is in your Grimoire's Journal now.", C(235, 196, 110))
				Magic.push(player)
				Ach.check(player)
			end
			Net.get("Note"):FireClient(player, { title = note.title, by = note.by, text = note.text })
		end)
	end
end

return Lore
