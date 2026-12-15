-- Personal lanterns, a compass pin and a route to the next reachable chapter objective.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Config = require(RS.Shared.Config)
local Ground = require(RS.Shared.Ground)
local Weather = require(script.Parent.Weather)
local Guide = {}
local player = Players.LocalPlayer
local C = Color3.fromRGB
local gold, ice, green = C(255, 215, 130), C(163, 234, 255), C(137, 248, 193)
local P = Config.Places

local function known(mask, n)
	return math.floor((mask or 0) / 2 ^ (n - 1)) % 2 == 1
end

local function route(pos)
	local waypoint = Weather.waypoint
	if waypoint then return waypoint.pos, waypoint.label, "Follow the signpost", "Waypoint" end
	local chapter = player:GetAttribute("Chapter") or 1
	local level = player:GetAttribute("Level") or 1
	local realm = Ground.realmAt(pos.X, pos.Z) or 1
	local mask = player:GetAttribute("Beacons") or 0
	local goal, title, hint
	if chapter == 1 then
		if mask < 7 then
			local lit = 0
			for i, lamp in ipairs(Config.Beacons) do
				if known(mask, i) then
					lit = lit + 1
				elseif not goal then
					goal = lamp
				end
			end
			title = "Star lanterns  " .. lit .. " / 3"
			hint = UIS.TouchEnabled and not UIS.KeyboardEnabled and "Tap each amber lantern to light it." or "Hit the three amber lanterns with Fireball."
		else
			goal, title = Config.Practice, "Lantern Glade"
			hint = "Reach level 3. Try Ice Shards, then Fireball on a slime."
		end
	elseif chapter == 2 then
		if level < 5 then
			goal, title = P.village, "Brookhollow"
			hint = "Prepare for the King. Find jobs in Brookhollow or clear the Spider Nest."
		elseif level < 15 then
			local target = level < 8 and "Goblin Camp" or level < 11 and "Slime Pond" or "Raider Camp"
			for _, camp in ipairs(Config.World.camps) do
				if camp.name == target then goal, title = camp.pos, camp.name end
			end
			hint = "Clear camps and study spells. The Hollow King is level " .. Config.KingLevel .. "."
		else
			goal, title = P.hollow + Vector3.new(0, 0, -20), "Crown Hollow"
			hint = "Defeat the Hollow King (Lv " .. Config.KingLevel .. ") south of the tower."
		end
	elseif chapter == 3 then
		local wards, freed = player:GetAttribute("Wards"), player:GetAttribute("Wardens")
		local lit, nextIndex = 0, nil
		for i = 1, 3 do
			if known(wards, i) then
				lit = lit + 1
			else
				local g = Config.Guardians[i]
				if not nextIndex or (Ground.realmAt(g.pos.X, g.pos.Z) == realm and known(freed, i)) then
					nextIndex = i
				end
			end
		end
		if nextIndex then
			local g = Config.Guardians[nextIndex]
			local ri = Ground.realmAt(g.pos.X, g.pos.Z)
			local r = Ground.realms[ri]
			if known(freed, nextIndex) then
				goal, title, hint = P.wards[nextIndex], "Ward stone", "Hold the prompt to relight the stone."
			else
				goal, title, hint = g.pos, g.name, "Defeat " .. g.name .. ". Weak to " .. (g.weak or "magic") .. "."
			end
			if ri ~= realm and realm == 1 then
				goal, title = r.portal, r.name
				hint = level < r.unlock and ("Reach level " .. r.unlock .. " to open this portal.") or ("Enter the portal to find " .. g.name .. ".")
			end
			hint = lit .. "/3 lit  ·  " .. hint
		end
	end
	if not goal then
		goal, title, hint = P.rift, "The Rift", "Face the endless waves behind Crown Hollow."
	end
	if realm ~= 1 and Ground.realmAt(goal.X, goal.Z) ~= realm then
		local r = Ground.realms[realm]
		local outward = Vector3.new(r.arrive.X - r.offset.X, 0, r.arrive.Z - r.offset.Z).Unit
		goal, title, hint = r.arrive - outward * 18, "Meadowvale", "Take the return portal or travel by map."
	end
	return goal, title, hint, Config.Story[chapter].title
end

local function lanterns()
	local folder = workspace:FindFirstChild("StarLanterns")
	if not folder then return end
	local mask = player:GetAttribute("Beacons")
	for _, model in ipairs(folder:GetChildren()) do
		local i = model:GetAttribute("Index")
		local gem = model:FindFirstChild("Heart")
		if i and gem then
			local lit = known(mask, i)
			if gem:GetAttribute("LitHere") ~= lit then
				gem:SetAttribute("LitHere", lit)
				local tint = lit and green or C(255, 143, 53)
				gem.Color = tint
				local light = gem:FindFirstChildOfClass("PointLight")
				if light then light.Color, light.Brightness = tint, lit and 3.2 or 1.6 end
				local flecks = gem:FindFirstChildOfClass("ParticleEmitter")
				if flecks then
					flecks.Color = ColorSequence.new(tint)
					flecks.Rate = lit and 12 or 5
				end
			end
		end
	end
end

function Guide.start(HUD, minimap)
	local new = HUD.new
	local pin = new("Frame", { Name = "Destination", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = gold, BorderSizePixel = 0, Rotation = 45, ZIndex = 9 }, minimap)
	new("UIStroke", { Color = C(60, 36, 11), Thickness = 1.7 }, pin)
	local distance = new("TextLabel", { Name = "Direction", Position = UDim2.fromOffset(8, 66), Size = UDim2.new(1, -18, 0, 20),
		TextColor3 = gold, Text = "", BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd }, HUD.tracker)
	local marker = new("Frame", { Name = "Heading", Size = UDim2.fromOffset(14, 14), Rotation = 45, AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1, Visible = false }, HUD.play)
	new("UIStroke", { Color = gold, Thickness = 2.1 }, marker)
	new("Frame", { Size = UDim2.fromOffset(5, 5), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = gold, BorderSizePixel = 0 }, marker)
	local confirm = new("TextLabel", { Name = "Hit", Position = UDim2.new(0.5, 0, 0.5, -42), Size = UDim2.fromOffset(170, 30),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 16, Text = "", TextStrokeTransparency = 1 }, HUD.play)
	local stroke = HUD.cross:FindFirstChildOfClass("UIStroke")
	RS.Remotes.Act.OnClientEvent:Connect(function(kind, label, killed)
		if kind ~= "hit" then return end
		local color = killed and gold or (label == "Frozen" and ice or green)
		HUD.cross.Size, stroke.Color = UDim2.fromOffset(18, 18), color
		TweenService:Create(HUD.cross, TweenInfo.new(0.23), { Size = UDim2.fromOffset(8, 8) }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), { Color = C(255, 250, 240) }):Play()
		if label ~= "" then
			confirm.Text, confirm.TextColor3 = string.upper(label), color
			confirm.TextTransparency, confirm.TextStrokeTransparency = 0, 0.22
			TweenService:Create(confirm, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.28), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	local elapsed, target, dist = 1, nil, 0
	RunService.RenderStepped:Connect(function(dt)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not HUD.play.Visible then return end
		local camera = workspace.CurrentCamera
		elapsed = elapsed + dt
		if elapsed > 0.2 then
			elapsed = 0
			local pos = root.Position
			local goal, name, hint, chapter = route(pos)
			Guide.target, target = goal, goal
			HUD.chapter.Text, HUD.objective.Text = chapter, hint
			dist = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(goal.X, 0, goal.Z)).Magnitude
			distance.Text = "◆  " .. name .. "   ·   " .. math.floor(dist + 0.5) .. " studs"
			if (pos - P.start).Magnitude < 170 then lanterns() end
		end
		if not target then return end
		local v = target - root.Position
		local dir = camera.CFrame.LookVector
		local yaw = math.atan2(dir.X, dir.Z)
		local x = v.Z * math.sin(yaw) - v.X * math.cos(yaw)
		local z = -v.X * math.sin(yaw) - v.Z * math.cos(yaw)
		local k = 71 / math.max(330, math.sqrt(x * x + z * z))
		pin.Position = UDim2.fromOffset(80 + x * k, 80 + z * k)
		local lamp = (player:GetAttribute("Chapter") or 1) == 1 and (player:GetAttribute("Beacons") or 0) < 7
		local point, visible = camera:WorldToViewportPoint(target + Vector3.new(0, lamp and 4.5 or 11, 0))
		local vs = camera.ViewportSize
		marker.Visible = visible and point.Y > vs.Y * 0.21 and point.Y < vs.Y * 0.86 and dist > (lamp and 7 or 28)
		if marker.Visible then
			marker.Position = UDim2.fromScale(point.X / vs.X, (point.Y + math.sin(os.clock() * 3) * 3) / vs.Y)
		end
	end)
end
return Guide
