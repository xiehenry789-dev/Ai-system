-- Picks a Roblox material for a shape from its colour and what it belongs to, so stone looks like
-- stone, armour like metal, ice like ice and bark like wood instead of everything being plastic.
local M = Enum.Material
local Mat = {}

-- what each kind of monster is made of (anything not listed is flesh, scales or cloth)
local HINTS = {
	golem = "stone", sentinel = "stone", obsidiangolem = "stone", magmagolem = "stone", g_kragmaw = "stone", oakheart = "wood",
	icegolem = "ice", frostslime = "ice", g_rimefang = "fur",
	crystalgolem = "crystal", crystalbeetle = "crystal", shardwisp = "crystal", g_prismwarden = "crystal",
	skeleton = "metal", skyguard = "metal", raider = "metal", archer = "metal", brute = "metal", g_bonetyrant = "metal", boss = "metal", g_seraph = "metal",
	frostwolf = "fur", lavahound = "fur", stalker = "fur", g_ashmaw = "fur", sporebeast = "fur",
}

function Mat.hint(name)
	return HINTS[name] or (string.find(name, "Villager") and "cloth") or (name == "Elder" or name == "Merchant") and "cloth" or "creature"
end

function Mat.pick(color, glow, hint)
	if glow then
		return M.Neon
	end
	local h, s, v = color:ToHSV()
	if hint == "crystal" and s > 0.15 then
		return M.Glass
	elseif hint == "ice" and v > 0.55 and s < 0.45 then
		return M.Ice
	elseif hint == "stone" and s < 0.3 then
		return M.Slate
	elseif hint == "metal" and s < 0.15 and v < 0.85 then
		return M.Metal
	elseif hint == "fur" and s < 0.45 then
		return M.Fabric
	elseif hint == "cloth" and v < 0.9 then
		return M.Fabric
	elseif hint == "wood" and h > 0.04 and h < 0.15 then
		return M.Wood
	elseif hint == "scenery" then
		if s < 0.14 and v > 0.25 and v < 0.85 then
			return M.Slate -- rocks and stone
		elseif h > 0.04 and h < 0.13 and s > 0.25 and v < 0.6 then
			return M.Wood -- trunks, logs, planks
		elseif h > 0.18 and h < 0.45 and s > 0.3 then
			return M.Grass -- leaves and bushes
		elseif s < 0.2 and v >= 0.85 then
			return M.Snow
		end
	elseif hint == "creature" and s < 0.1 and v > 0.2 and v < 0.7 then
		return M.Slate
	end
	return M.SmoothPlastic
end

return Mat
