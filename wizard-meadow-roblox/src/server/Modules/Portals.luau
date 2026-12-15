-- The ways between the realms. Round the rim of the meadow stand twelve portal arches, each
-- facing out towards the land it opens onto, its name and the level it asks of you above it.
-- Walk into one and you are through; in every realm a portal home waits where you arrive.
-- Fall off the edge of a floating realm and the void throws you back, a little bruised.
-- The cavern realms get glowing crystals and mushrooms so they are never quite dark.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local Ground = require(Shared:WaitForChild("Ground"))
local W = require(Shared:WaitForChild("WorldData"))

local Portals = { list = {} }
local lastRealm = {}
local C = Color3.fromRGB
local M = Enum.Material

-- each realm's colour, from its school of magic
local ELEMENT = {
	fire = C(255, 122, 42), frost = C(143, 227, 255), storm = C(255, 228, 92), nature = C(125, 255, 106), poison = C(122, 255, 90),
	earth = C(214, 168, 120), wind = C(180, 255, 228), arcane = C(255, 122, 217), shadow = C(150, 100, 230), light = C(255, 240, 180),
}
local function realmColour(ri)
	local r = Ground.realms[ri]
	return r and ELEMENT[r.element] or C(200, 200, 255)
end

local function arch(pos, out, color, title, sub, folder)
	local cf = CFrame.lookAt(pos, pos + out)
	local stone = C(96, 94, 108)
	for _, sx in ipairs({ -1, 1 }) do
		Util.part({ Size = Vector3.new(3, 18, 3), CFrame = cf * CFrame.new(sx * 7.5, 9, 0), Material = M.Slate, Color = stone, Parent = folder })
		Util.part({ Size = Vector3.new(4.4, 2, 4.4), CFrame = cf * CFrame.new(sx * 7.5, 1, 0), Material = M.Slate, Color = stone:Lerp(C(0, 0, 0), 0.2), Parent = folder })
		local rune = Util.part({ Size = Vector3.new(3.2, 1.2, 3.2), CFrame = cf * CFrame.new(sx * 7.5, 12, 0), Material = M.Neon, Color = color, CanCollide = false, Parent = folder })
		rune.Transparency = 0.2
	end
	Util.part({ Size = Vector3.new(19, 3, 3.4), CFrame = cf * CFrame.new(0, 19.5, 0), Material = M.Slate, Color = stone, Parent = folder })
	-- the swirl you step through
	local gate = Util.part({ Name = "Gate", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 15, 15), CFrame = cf * CFrame.new(0, 9.5, 0) * CFrame.Angles(0, math.rad(90), 0),
		Material = M.Neon, Color = color, Transparency = 0.35, CanCollide = false, CanQuery = false, Parent = folder })
	local a = Instance.new("Attachment")
	a.Parent = gate
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color:Lerp(C(255, 255, 255), 0.5), color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.8, 1.6)
	pe.Speed = NumberRange.new(2, 6)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 40
	pe.Parent = a
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 26
	light.Brightness = 2.5
	light.Parent = gate
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 56)
	bb.StudsOffset = Vector3.new(0, 14, 0)
	bb.MaxDistance = 220
	bb.Parent = gate
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0.6, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fantasy
	t.TextScaled = true
	t.TextColor3 = C(255, 246, 225)
	t.TextStrokeTransparency = 0.3
	t.Text = title
	t.Parent = bb
	local u = Instance.new("TextLabel")
	u.Size = UDim2.new(1, 0, 0.4, 0)
	u.Position = UDim2.fromScale(0, 0.6)
	u.BackgroundTransparency = 1
	u.Font = Enum.Font.GothamBold
	u.TextScaled = true
	u.TextColor3 = color:Lerp(C(255, 255, 255), 0.4)
	u.TextStrokeTransparency = 0.3
	u.Text = sub
	u.Parent = bb
	return gate
end

-- where you come out of a portal, standing on the ground a little in front of it
local function landing(pos, toward)
	local p = pos + toward * 14
	return Vector3.new(p.X, Ground.h(p.X, p.Z) + 5, p.Z)
end

local function travel(player, root, to, facing, realm)
	local Land = require(script.Parent.Land)
	if not Land.done then
		Land.buildNear(to, 260)
	end
	Net.get("Fade"):FireClient(player, 0.9)
	Util.streamTo(player, to)
	if root.Parent then
		root.CFrame = CFrame.lookAt(to, to + facing)
		root.AssemblyLinearVelocity = Vector3.zero
		Net.get("FX"):FireAllClients("burst", to, 6, realmColour(realm), "arcane")
	end
end

-- glowing crystals and mushrooms on a cavern's floor
local function lightCavern(ri, folder)
	local r = Ground.realms[ri]
	local b, o = r.bbox, r.offset
	local placed, tries = 0, 0
	local color = realmColour(ri)
	while placed < 70 and tries < 4000 do
		tries = tries + 1
		local ox, oz = b[1] + math.random() * (b[2] - b[1]), b[3] + math.random() * (b[4] - b[3])
		local who, margin = Ground.assign(ox / 3, oz / 3)
		if who == ri and margin > 0.15 then
			placed = placed + 1
			local x, z = ox + o.X, oz + o.Z
			local base = Vector3.new(x, Ground.h(x, z), z)
			local tint = (placed % 3 == 0) and C(120, 220, 255) or color
			local cluster = Util.folder("Glow", folder)
			for k = 1, math.random(2, 4) do
				local h = 4 + math.random() * 9
				Util.part({ Size = Vector3.new(1.6, h, 1.6), CFrame = CFrame.new(base + Vector3.new(math.random(-3, 3), h / 2 - 1, math.random(-3, 3))) * CFrame.Angles(math.random() * 0.5 - 0.25, math.random() * 6, math.random() * 0.5 - 0.25),
					Material = M.Neon, Color = tint, Transparency = 0.15, Parent = cluster })
			end
			local glow = Util.part({ Size = Vector3.one, Position = base + Vector3.new(0, 5, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = cluster })
			local light = Instance.new("PointLight")
			light.Color = tint
			light.Range = 36
			light.Brightness = 1.8
			light.Shadows = false
			light.Parent = glow
		end
	end
end

function Portals.build()
	local folder = Util.folder("Portals", workspace)
	for ri = 2, #Ground.realms do
		local r = Ground.realms[ri]
		local b = { sub = r.sub }
		local color = realmColour(ri)
		-- in the meadow, on the rim, facing out towards the realm
		local p = r.portal
		local out = Vector3.new(p.X, 0, p.Z).Unit
		local hubPos = Vector3.new(p.X, Ground.h(p.X, p.Z), p.Z)
		arch(hubPos, out, color, r.name, r.kind == "sky" and ("Above the clouds · level " .. r.unlock) or r.kind == "under" and ("Beneath the world · level " .. r.unlock) or ("Level " .. r.unlock), folder)
		-- in the realm, where you arrive, facing back the way you came
		local a = r.arrive
		local awayFromHub = Vector3.new(a.X - r.offset.X, 0, a.Z - r.offset.Z).Unit
		local back = a - awayFromHub * 18
		local backPos = Vector3.new(back.X, Ground.h(back.X, back.Z), back.Z)
		arch(backPos, -awayFromHub, C(118, 176, 82), "Meadowvale", "The way home", folder)
		Portals.list[ri] = { realm = r, biome = b, hub = hubPos, out = out, back = backPos, awayFromHub = awayFromHub, color = color }
		if r.kind == "under" then
			lightCavern(ri, Util.folder(r.name, workspace))
		end
	end
end

function Portals.start()
	local told = {}
	local start = W.places.start.pos
	-- when you die in a realm you come back at its portal home, not all the way back in the meadow
	local function watch(player)
		player.CharacterAdded:Connect(function(char)
			if player:GetAttribute("RestAt") then
				return -- Rest brings you back where you last rested
			end
			local ri = lastRealm[player]
			local p = ri and ri > 1 and Portals.list[ri]
			if p then
				local root = char:WaitForChild("HumanoidRootPart", 10)
				task.wait(0.1)
				if root then
					local to = landing(p.realm.arrive, p.awayFromHub)
					Util.streamTo(player, to)
					root.CFrame = CFrame.lookAt(to, to + p.awayFromHub)
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in ipairs(Players:GetPlayers()) do
				local root, hum = Util.alive(player)
				if root then
					local pos = root.Position
					for ri, p in pairs(Portals.list) do
						local dHub = Vector3.new(pos.X - p.hub.X, 0, pos.Z - p.hub.Z).Magnitude
						local dBack = Vector3.new(pos.X - p.back.X, 0, pos.Z - p.back.Z).Magnitude
						if dHub < 6 and math.abs(pos.Y - p.hub.Y - 4) < 9 then
							local level = player:GetAttribute("Level") or 1
							if level >= p.realm.unlock then
								travel(player, root, landing(p.realm.arrive, p.awayFromHub), p.awayFromHub, ri)
								Net.notify(player, p.realm.name, p.color, "banner")
								Net.notify(player, p.biome and p.biome.sub or "", C(242, 230, 202), "banner2")
							elseif not told[player] or os.clock() - told[player] > 3 then
								told[player] = os.clock()
								Net.notify(player, "The portal will not open for you yet. Reach level " .. p.realm.unlock .. " to enter " .. p.realm.name .. ".", C(240, 180, 150))
								Net.get("Move"):FireClient(player, "knock", -p.out * 40 + Vector3.new(0, 20, 0))
							end
							break
						elseif dBack < 6 and math.abs(pos.Y - p.back.Y - 4) < 9 then
							travel(player, root, landing(p.hub, -p.out), -p.out, 1)
							Net.notify(player, "Meadowvale", C(118, 176, 82), "banner")
							break
						end
					end
					-- off the edge of the world: back onto the land, a little hurt
					local ri, r = Ground.realmAt(pos.X, pos.Z)
					if ri and pos.Y > (r.offset.Y - 120) then
						lastRealm[player] = ri
					elseif not ri and lastRealm[player] then
						ri = lastRealm[player]
						r = Ground.realms[ri]
					end
					local floor = (r and r.offset.Y or 0) - 260
					if pos.Y < floor then
						local to
						if r and ri > 1 and Portals.list[ri] then
							to = landing(r.arrive, Portals.list[ri].awayFromHub)
						else
							to = Vector3.new(start.X, Ground.h(start.X, start.Z) + 5, start.Z)
						end
						task.spawn(Util.streamTo, player, to)
						root.CFrame = CFrame.new(to)
						root.AssemblyLinearVelocity = Vector3.zero
						if hum then
							hum.Health = math.max(1, hum.Health - hum.MaxHealth * 0.15)
						end
						Net.notify(player, "The void throws you back.", C(200, 180, 255))
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		told[p] = nil
		lastRealm[p] = nil
	end)
end

return Portals
