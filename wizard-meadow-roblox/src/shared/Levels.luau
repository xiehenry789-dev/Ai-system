-- Levels 1 to 1000: how much experience each level takes, how strong a wizard and a monster are
-- at a level, what a kill is worth, which spells can be learned when, and how strong each realm's
-- creatures are. Everything that scales with level asks here, so it all stays in step.
local Levels = { MAX = 1000, MAX_RANK = 10 }

-- strength at a level: health, spell power, monster health and damage all grow by this
function Levels.power(level)
	return 1 + 0.06 * (math.clamp(level or 1, 1, 2000) - 1)
end

-- experience a monster of this level gives
function Levels.xpFor(level)
	return math.floor(8 + 3.2 * (level or 1))
end

-- experience needed to go from this level to the next: about 6 even-level kills at the start,
-- growing slowly to about 26 near the top
function Levels.xpToNext(level)
	level = math.clamp(level or 1, 1, Levels.MAX)
	return math.floor((8 + 3.2 * level) * (6 + level * 0.02))
end

-- gold a monster of this level drops
function Levels.goldFor(level)
	level = level or 1
	return math.floor(1 + level * 0.3), math.floor(3 + level * 0.6)
end

-- a wizard's health at a level
function Levels.health(level)
	return math.floor(100 * Levels.power(level))
end

-- the level each spell can first be learned at: the first tier early on, the fifth near the top
local TIER_RANGE = { { 1, 45 }, { 50, 220 }, { 230, 450 }, { 460, 700 }, { 710, 950 } }
local spellLevel = nil
function Levels.spellLevel(i)
	if not spellLevel then
		spellLevel = {}
		local Book = require(script.Parent:WaitForChild("Spellbook"))
		local byTier = {}
		for idx, s in ipairs(Book.Spells) do
			byTier[s.tier] = byTier[s.tier] or {}
			table.insert(byTier[s.tier], idx)
		end
		for tier, list in pairs(byTier) do
			local r = TIER_RANGE[tier] or TIER_RANGE[5]
			for n, idx in ipairs(list) do
				spellLevel[idx] = math.floor(r[1] + (r[2] - r[1]) * ((n - 1) / math.max(1, #list - 1)))
			end
		end
		spellLevel[8] = 2 -- Ice Shards, also earned through the lantern trial
		spellLevel[1] = 1 -- Fireball, which everyone starts with
	end
	return spellLevel[i] or 1
end

-- The last few spells have fewer than 90 levels left before the cap.
function Levels.rankLevel(i, currentRank)
	local first = Levels.spellLevel(i)
	local interval = math.min(10, (Levels.MAX - first) / (Levels.MAX_RANK - 1))
	return math.min(Levels.MAX, first + math.floor(interval * currentRank + 0.5))
end

-- each realm's creatures, from weakest to strongest (realm 1 is the meadow)
Levels.BANDS = {
	{ 1, 30 }, -- Meadowvale
	{ 25, 130 }, -- the Frozen Peaks
	{ 100, 260 }, -- the Mire Below
	{ 220, 420 }, -- the Wild South
	{ 380, 600 }, -- the Burning Lands
	{ 550, 800 }, -- the Far Shore
	{ 750, 1000 }, -- Skyreach
}
-- a level within a realm's band, t from 0 (its gentlest corner) to 1 (its deadliest)
function Levels.inBand(realm, t)
	local b = Levels.BANDS[realm] or Levels.BANDS[1]
	return math.floor(b[1] + (b[2] - b[1]) * math.clamp(t, 0, 1) + 0.5)
end

-- how a monster's level compares to yours, for the colour of its name
function Levels.danger(monster, player)
	local d = monster - player
	if d <= -10 then
		return "trivial"
	elseif d <= -3 then
		return "easy"
	elseif d < 3 then
		return "even"
	elseif d < 10 then
		return "hard"
	end
	return "deadly"
end

-- big numbers short: 12400 -> "12.4k"
function Levels.short(n)
	n = math.floor(n or 0)
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000)
	elseif n >= 10000 then
		return string.format("%.1fk", n / 1000)
	end
	return tostring(n)
end

return Levels
