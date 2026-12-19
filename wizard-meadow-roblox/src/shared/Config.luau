-- Wizard Meadow: everything the server and the players' clients both need to know.
-- Distances are in studs (a Roblox character is about 5 studs tall).

local Config = {}

-- Where things are: the browser game's own map, in studs (its metres x 3). See WorldData/Ground.
local W = require(script.Parent:WaitForChild("WorldData"))
Config.World = W
local function village(name)
	for _, v in ipairs(W.villages) do
		if v.name == name then
			return v.pos
		end
	end
	return nil
end
local function guard(id)
	for _, g in ipairs(W.guards) do
		if g.id == id then
			return g
		end
	end
	return nil
end
-- a ward stone stands on the near side of each of the three Wardens' lairs
local Ground = require(script.Parent:WaitForChild("Ground"))
local function wardOf(id)
	local g = guard(id)
	local toward = (Vector3.new(0, g.pos.Y, 0) - g.pos).Unit
	return Ground.at(g.pos + toward * (g.r + 30))
end
Config.Places = {
	tower = W.places.tower.pos,
	village = village("Brookhollow"),
	eastmere = village("Eastmere"),
	hollow = W.places.crown.pos,
	lake = W.places.lake.pos,
	wards = { wardOf("rimefang"), wardOf("mothermire"), wardOf("bonetyrant") },
	cottage = W.places.cot.pos,
	ruins = W.places.ruin.pos,
	stones = W.places.stones.pos,
	well = W.places.well.pos,
	mill = W.places.mill.pos,
	start = W.places.start.pos,
	rift = nil, -- set below, once Ground is loaded: in the meadow, behind Crown Hollow
	camps = {},
}
for _, c in ipairs(W.camps) do
	table.insert(Config.Places.camps, c.pos)
end
-- The lanterns are individual targets. Progress is personal to each wizard.
Config.Beacons = { Vector3.new(3, 5, 49), Vector3.new(-13, 4.8, 61), Vector3.new(19, 4.8, 61) }
Config.Practice = Ground.at(Vector3.new(-113, 0, 105))
Config.IceSpell = 8
local Levels = require(script.Parent:WaitForChild("Levels"))
Config.LeaderBonus = 2
Config.KingLevel = Levels.inBand(1, 0.9) + Config.LeaderBonus
-- Keep several options between the practice encounter and the first boss.
local meadowLevels = { ["Spider Nest"] = 3, ["Goblin Camp"] = 6, ["Slime Pond"] = 9,
	["Raider Camp"] = 12, ["Ogre Den"] = 15, ["Wisp Shrine"] = 18, ["Golem Quarry"] = 21 }
local lo, hi = {}, {}
for _, camp in ipairs(W.camps) do
	local realm = Ground.realmAt(camp.pos.X, camp.pos.Z) or 1
	lo[realm] = math.min(lo[realm] or math.huge, camp.lv)
	hi[realm] = math.max(hi[realm] or -math.huge, camp.lv)
end
for _, camp in ipairs(W.camps) do
	local realm = Ground.realmAt(camp.pos.X, camp.pos.Z) or 1
	local t = hi[realm] > lo[realm] and (camp.lv - lo[realm]) / (hi[realm] - lo[realm]) or 0.5
	camp.level = (realm == 1 and meadowLevels[camp.name]) or Levels.inBand(realm, 0.05 + t * 0.8)
end
Config.Places.rift = Ground.at(W.places.crown.pos + Vector3.new(-110, 0, 120))

-- Every creature fights differently, and wears its model from the browser game (mesh).
-- style: melee, lunge (leaps at you), ranged (keeps its distance and shoots), tank (slams the ground).
-- fly: how high it hovers, in studs.
local C3 = Color3.fromRGB
Config.Enemies = {
	slime = { name = "Bog Slime", mesh = "greenslime", hp = 70, damage = 10, speed = 10, range = 6, aggro = 60, style = "lunge", color = C3(100, 200, 80) },
	wolf = { name = "Frost Wolf", mesh = "frostwolf", hp = 60, damage = 9, speed = 22, range = 6, aggro = 90, style = "lunge", color = C3(230, 236, 245) },
	wisp = { name = "Hollow Wisp", mesh = "wisp", hp = 36, damage = 7, speed = 14, range = 34, aggro = 80, style = "ranged", fly = 7, color = C3(170, 110, 255) },
	archer = { name = "Goblin Archer", mesh = "archer", hp = 40, damage = 6, speed = 13, range = 40, aggro = 85, style = "ranged", color = C3(150, 120, 70) },
	spider = { name = "Cave Spider", mesh = "spider", hp = 27, damage = 5, speed = 19, range = 5, aggro = 70, style = "lunge", color = C3(40, 30, 40) },
	brute = { name = "Ogre Brute", mesh = "brute", hp = 152, damage = 12, speed = 10, range = 8, aggro = 70, style = "tank", color = C3(130, 150, 100) },
	stalker = { name = "Shadow Panther", mesh = "stalker", hp = 104, damage = 10, speed = 22, range = 7, aggro = 90, style = "lunge", color = C3(30, 28, 40) },
	oakheart = { name = "Oakheart", mesh = "oakheart", hp = 336, damage = 13, speed = 6, range = 12, aggro = 60, style = "tank", color = C3(80, 130, 60) },
	shroomling = { name = "Shroomfolk", mesh = "shroomling", hp = 136, damage = 11, speed = 13, range = 6, aggro = 65, style = "melee", color = C3(150, 90, 200) },
	junglespider = { name = "Jungle Spider", mesh = "junglespider", hp = 110, damage = 10, speed = 15, range = 9, aggro = 75, style = "lunge", color = C3(80, 160, 70) },
	bog = { name = "Mire Gator", mesh = "bog", hp = 224, damage = 14, speed = 13, range = 10, aggro = 65, style = "tank", color = C3(70, 140, 70) },
	crab = { name = "Reef Crab", mesh = "crab", hp = 128, damage = 11, speed = 15, range = 8, aggro = 60, style = "melee", color = C3(240, 120, 60) },
	mirebeetle = { name = "Mire Beetle", mesh = "mirebeetle", hp = 120, damage = 10, speed = 12, range = 8, aggro = 60, style = "melee", color = C3(60, 90, 50) },
	skeleton = { name = "Skeleton Knight", mesh = "skeleton", hp = 112, damage = 10, speed = 11, range = 7, aggro = 75, style = "melee", color = C3(230, 226, 210) },
	ghost = { name = "Banshee", mesh = "ghost", hp = 88, damage = 9, speed = 13, range = 30, aggro = 80, style = "ranged", fly = 4, color = C3(220, 240, 255) },
	golem = { name = "Stone Golem", mesh = "golem", hp = 240, damage = 16, speed = 7, range = 10, aggro = 60, style = "tank", color = C3(140, 130, 120) },
	gravebat = { name = "Grave Bat", mesh = "gravebat", hp = 60, damage = 7, speed = 18, range = 6, aggro = 85, style = "lunge", fly = 6, color = C3(60, 40, 70) },
	king = { name = "The Hollow King", mesh = "boss", hp = 1600, damage = 22, speed = 13, range = 12, aggro = 110, style = "tank", boss = true, color = C3(58, 54, 70) },
}
-- every other creature of the browser game, from its own numbers (speeds and sizes x3, a little
-- gentler on health and damage, as above). The imps are gone: other monsters stand in for them.
Config.Alias = { greenslime = "slime", frostwolf = "wolf", boss = "king", imp = "archer", fireimp = "emberelem", cinderimp = "emberelem" }
local RANGED = { wisp = true, archer = true, swampwisp = true, shardwisp = true, stormwisp = true, ghost = true, raider = true, naga = true, mummy = true, skyguard = true, emberelem = true }
for key, t in pairs(W.etypes) do
	local kind = Config.Alias[key] or key
	if not Config.Enemies[kind] and not Config.Alias[key] then
		local style = (RANGED[key] or t.ranged) and "ranged" or ((t.mass or 1) >= 3 or (t.r or 0.5) >= 0.9) and "tank" or (t.speed or 4) >= 6 and "lunge" or "melee"
		Config.Enemies[kind] = {
			name = t.name, mesh = key, hp = math.floor((t.hp or 60) * 0.8), damage = math.max(4, math.floor((t.dmg or 10) * 0.75)), speed = (t.speed or 4) * 3,
			range = style == "ranged" and 34 or math.max(6, (t.reach or 1.5) * 3 + 2), aggro = (t.aggro or 20) * 3.6, style = style,
			fly = t.fly and t.fly * 3 or nil, color = C3(150, 150, 150),
		}
	end
end
-- which Roblox kind stands in for one of the browser game's monster types (a crew entry may end in * for its leader)
function Config.kindOf(webType)
	webType = string.gsub(webType, "%*", "")
	return Config.Alias[webType] or webType
end
for kind, e in pairs(Config.Enemies) do
	local lv = W.levels[e.mesh] or W.levels[kind]
	e.level = e.level or lv or 1
	e.kind = kind
	e.xp = e.xp or math.floor(e.hp * 0.22 + 6)
	e.gold = e.gold or { math.max(1, math.floor(e.hp / 60)), math.max(2, math.floor(e.hp / 30)) }
end
Config.Enemies.king.xp = 450
Config.Enemies.king.gold = { 80, 120 }

-- the land guardians, one in each biome where the browser game has them. The first three are the
-- Wardens of the story, each holding a ward stone dark; the rest are there to be found.
local SUPPORTED = { charge = true, nova = true, rain = true, pools = true, summon = true }
Config.Guardians = {}
local BossRigs = require(script.Parent:WaitForChild("Models")).Rigs
for _, id in ipairs({ "rimefang", "mothermire", "bonetyrant", "pyraxis", "sekhmara", "prismwarden", "kharr", "thornwood", "stormbeak", "ashmaw", "kragmaw", "sporemother" }) do
	local g = guard(id)
	if g then
		local base = Config.Enemies[Config.kindOf(g.base)]
		local abilities, adds = {}, {}
		for _, m in ipairs(g.moves) do
			if SUPPORTED[m] then
				table.insert(abilities, m)
			end
		end
		for _, m in ipairs(g.minions) do
			table.insert(adds, Config.kindOf(m))
		end
		table.insert(Config.Guardians, {
			-- the guardian's own model where it has one, else its kind's
			id = g.id, name = g.name, title = g.title, mesh = (BossRigs and BossRigs["g_" .. g.id]) and ("g_" .. g.id) or (base and base.mesh or "golem"), scale = (BossRigs and BossRigs["g_" .. g.id]) and 1 or g.scale, ward = #Config.Guardians < 3 and #Config.Guardians + 1 or nil,
			hp = 900 + g.lv * 60, damage = 12 + g.lv, speed = base and math.min(20, base.speed * 0.9) or 12, abilities = abilities, adds = adds, color = g.color,
			pos = g.pos, level = Levels.inBand(Ground.realmAt(g.pos.X, g.pos.Z) or 1, 1), weak = g.weak,
		})
	end
end
for _, g in ipairs(Config.Guardians) do
	g.boss = true
	g.range = 14
	g.aggro = 100
	g.xp = 300
	g.gold = { 50, 80 }
end

-- Each village's elder has a chain of jobs, offered one at a time (names from the browser game).
-- goal: kill (a monster kind, n), item (bring n of something), camp (clear a camp of that kind), talk
Config.Elders = {
	Brookhollow = { name = "Elder Maren", chain = { "village", "silk", "slimes", "king", "wolves", "crypt" } },
	Eastmere = { name = "Elder Tobin", chain = { "ogres", "wisps", "gators", "spores", "oak" } },
}
Config.Quests = {
	village = { name = "Find the Villages", desc = "Meet Elder Maren in Brookhollow. A few supplies will help you begin your journey.", goal = { type = "talk" }, reward = { xp = 40, items = { moonpetal = 2, sunleaf = 2 } } },
	silk = { name = "Webs in the Meadow", desc = "Bring 5 Spider Silk. Cave spiders nest north-west of the tower, at the Spider Nest.", goal = { type = "item", what = "silk", n = 5 }, reward = { xp = 150, gold = 40, items = { potion = 2 } } },
	slimes = { name = "Slime Season", desc = "Defeat 6 Bog Slimes. They gather at the Slime Pond north of the tower.", goal = { type = "kill", what = "slime", n = 6 }, reward = { xp = 120, gold = 30, items = { dust = 3 } } },
	wolves = { name = "The Wolf Den", desc = "Clear out a pack of Frost Wolves in the Frozen Peaks (Frost Shrine near Rimegate).", goal = { type = "camp", what = "wolf" }, reward = { xp = 220, gold = 60, items = { bigpotion = 1 } } },
	crypt = { name = "Bones in the Hollow", desc = "Defeat 5 Skeleton Knights in the caverns of the Mire Below (Moss Shrine near Reedhaven).", goal = { type = "kill", what = "skeleton", n = 5 }, reward = { xp = 300, gold = 80, items = { rshadow = 1 } } },
	king = { name = "The Crown", desc = "End the Hollow King in Crown Hollow, south of the tower.", goal = { type = "kill", what = "king", n = 1 }, reward = { xp = 500, gold = 150, items = { heart = 1 } } },
	ogres = { name = "Ogre Trouble", desc = "Defeat 3 Ogre Brutes at the Ogre Den, north-east of the tower.", goal = { type = "kill", what = "brute", n = 3 }, reward = { xp = 200, gold = 50, items = { tusk = 2 } } },
	wisps = { name = "Lights in the Meadow", desc = "Defeat 6 Hollow Wisps that drift round the tower.", goal = { type = "kill", what = "wisp", n = 6 }, reward = { xp = 150, gold = 40, items = { essence = 3 } } },
	gators = { name = "Gator Hunt", desc = "Defeat 2 Mire Gators in the Mire Below (Moss Shrine near Reedhaven).", goal = { type = "kill", what = "bog", n = 2 }, reward = { xp = 220, gold = 60, items = { scale = 3 } } },
	spores = { name = "Spores", desc = "Bring 6 Bog Moss. Slimes and shroomfolk carry it.", goal = { type = "item", what = "bogmoss", n = 6 }, reward = { xp = 180, gold = 50, items = { potion = 2 } } },
	oak = { name = "The Oakheart", desc = "Fell the Oakheart at the Heart of the Old Wood, west of the tower.", goal = { type = "kill", what = "oakheart", n = 1 }, reward = { xp = 350, gold = 100, items = { vineroot = 3 } } },
}

-- Wanderers: people met out in the ruins, each with a story that moves across the realms. Each job
-- is offered and handed in where `at` says (a ruin of that kind in that realm, a realm's arrival
-- point, or a waystone); you find the wanderer there, and nowhere else, while that job is theirs.
-- goal: visit (reach a ruin), kill (a kind, a realm's own monsters `realmKind`, or a great foe
-- "foe<realm>"), item. {site}, {realm} and {kind} in the text are filled in by the server.
Config.Wanderers = {
	Seris = { name = "Seris, the Ashen Pilgrim", title = "A pilgrim of a burned order", look = "Villager3", chain = { "seris1", "seris2", "seris3", "seris4" },
		voice = { hi = "Oh. Another one who walks. Sit, if the stones will let you.", offer = { "My order kept the names of the great foes. The book burned. I mean to see each one with my own eyes.", "You came. Good. I could not do this next part alone.", "Again you find me. The road is kinder with two.", "One more, and then I can write the last page." },
			wait = "The road is long. I am patient.", done = "The book is written again, in my hand. Your name is in it, near the end. Go well." } },
	Oswin = { name = "Brother Oswin", title = "Keeper of lanterns for the dead", look = "Elder", chain = { "oswin1", "oswin2", "oswin3", "oswin4" },
		voice = { hi = "Mind the candles. Every one is somebody.", offer = { "My lanterns are going out, and I am out of oil.", "Something keeps walking in my crypt at night. It isn't the dead. The dead are polite.", "The fens below have graves too, and nobody to light them.", "There is a thing in the meadow wearing the roots of a whole orchard. My lanterns tremble when it moves." },
			wait = "The candles will wait. They are good at it.", done = "Every lantern lit. You'll have one too, someday. I'll see to it." } },
	Hadria = { name = "Captain Hadria", title = "Last of the Broken Banner", look = "Villager2", chain = { "hadria1", "hadria2", "hadria3", "hadria4" },
		voice = { hi = "Stand straight. You're in a fort. What's left of one.", offer = { "This was ours. The walls remember. The things inside do not.", "A fort is blind without its towers. Go and look out for me.", "There's a bastion in the south held by worse than these. My last orders were to hold it.", "Something under the sand ate my company. I would like it to stop eating." },
			wait = "Report back when it's done. Not before.", done = "The banner's mended. Not much of a company: one captain and one wizard. It'll do." } },
	Vey = { name = "Vey the Cartographer", title = "Drawing the world as it is now", look = "Merchant", chain = { "vey1", "vey2", "vey3", "vey4" },
		voice = { hi = "Don't step on that, it's the north. Well, it was.", offer = { "Every map I own is wrong since the wards failed. Help me fill in the corners.", "Next corner. Higher, colder, mind your fingers.", "The Far Shore. Nobody's drawn it and come back. You will, though. You look lucky.", "One last blank: the top of the sky. Something there doesn't like being drawn." },
			wait = "Blank paper is the loneliest thing.", done = "Finished. The whole world, wrong in only nine places. A record." } },
}
local WQ = {
	seris1 = { name = "A Pilgrim at the Stones", at = { ruin = "circle", realm = 1 }, desc = "Seris wants to pray at {site}, but not alone. Go there first and see it is safe.", goal = { type = "visit", site = { ruin = "crypt", realm = 1 } }, reward = { xp = 180, gold = 60, items = { potion = 2 } }, after = "Seris is going into The Frozen Peaks. Find her by {next}." },
	seris2 = { name = "The Frost That Remembers", at = { ruin = "fort", realm = 2 }, desc = "Seris has found where Isveil sleeps, behind a wall of mist in {realm}. Wake it, and end it.", goal = { type = "kill", what = "foe2", n = 1 }, reward = { xp = 2500, gold = 600, items = { bigpotion = 2 } }, after = "Seris goes down into the Mire. Look for her at {next}." },
	seris3 = { name = "Prayers for the Abbot", at = { ruin = "statue", realm = 3 }, desc = "Something still prays beneath the fen of {realm}: the Drowned Abbot. Seris wants it silent.", goal = { type = "kill", what = "foe3", n = 1 }, reward = { xp = 6000, gold = 1500, items = { bigpotion = 2 } }, after = "Seris will wait for you in the Burning Lands, at {next}." },
	seris4 = { name = "The Furnace Oath", at = { ruin = "colonnade", realm = 5 }, desc = "Ignavar keeps an oath to a fire that went out. Seris asks you to release him.", goal = { type = "kill", what = "foe5", n = 1 }, reward = { xp = 20000, gold = 5000, items = { heart = 1, bigpotion = 3 } } },
	oswin1 = { name = "Lantern Oil", at = { ruin = "crypt", realm = 1 }, desc = "Bring Brother Oswin 3 Wisp Essence, to keep the crypt's lanterns lit.", goal = { type = "item", what = "essence", n = 3 }, reward = { xp = 150, gold = 50, items = { potion = 2 } } },
	oswin2 = { name = "Footsteps in the Crypt", at = { ruin = "crypt", realm = 1 }, desc = "Defeat 6 {kind} prowling round {realm}.", goal = { type = "kill", realmKind = 1, n = 6 }, reward = { xp = 300, gold = 90, items = { dust = 4 } }, after = "Oswin is going to light the graves of the Mire Below. Find him at {next}." },
	oswin3 = { name = "Graves Without Light", at = { ruin = "crypt", realm = 3 }, desc = "Find the drowned graves at {site} and come back to tell Oswin what is there.", goal = { type = "visit", site = { ruin = "colonnade", realm = 3 } }, reward = { xp = 3000, gold = 700, items = { bigpotion = 1 } }, after = "Oswin has gone home to the meadow. He'll be at {next}." },
	oswin4 = { name = "The Rootbound", at = { ruin = "crypt", realm = 1 }, desc = "Gorrowmaw, the Rootbound, waits behind a wall of mist in Meadowvale. Fell it.", goal = { type = "kill", what = "foe1", n = 1 }, reward = { xp = 1200, gold = 400, items = { bigpotion = 2, heart = 1 } } },
	hadria1 = { name = "Retake the Gate", at = { ruin = "fort", realm = 1 }, desc = "Defeat 5 {kind} in {realm} for Captain Hadria.", goal = { type = "kill", realmKind = 1, n = 5 }, reward = { xp = 220, gold = 70, items = { potion = 2 } } },
	hadria2 = { name = "Signal Fires", at = { ruin = "fort", realm = 1 }, desc = "Climb {site} and look out from the top.", goal = { type = "visit", site = { ruin = "watchtower", realm = 1 }, top = true }, reward = { xp = 260, gold = 80, items = { dust = 4 } }, after = "Hadria marches south, to the Wild South. Find her at {next}." },
	hadria3 = { name = "The Southern Bastion", at = { ruin = "fort", realm = 4 }, desc = "Defeat 8 {kind} in {realm}.", goal = { type = "kill", realmKind = 4, n = 8 }, reward = { xp = 9000, gold = 2000, items = { bigpotion = 2 } } },
	hadria4 = { name = "Mother of Dunes", at = { ruin = "fort", realm = 4 }, desc = "Khepra, Mother of Dunes, sleeps behind a wall of mist in {realm}. Wake her and end her.", goal = { type = "kill", what = "foe4", n = 1 }, reward = { xp = 14000, gold = 3500, items = { heart = 1, bigpotion = 3 } } },
	vey1 = { name = "Blank Corners", at = { way = 1 }, desc = "Find {site} and see what is there, so Vey can draw it.", goal = { type = "visit", site = { ruin = "statue", realm = 1 } }, reward = { xp = 160, gold = 50, items = { feather = 2 } } },
	vey2 = { name = "Of Stone and Sky", at = { way = 1 }, desc = "Find {site}, up in {realm}.", goal = { type = "visit", site = { ruin = "circle", realm = 2 } }, reward = { xp = 900, gold = 250, items = { potion = 3 } }, after = "Vey is off to the Far Shore. Meet them at {next}." },
	vey3 = { name = "The Far Shore", at = { arrive = 6 }, desc = "Orrin Deepcrown rules the reefs of {realm}. Vey cannot draw past it. Fell it.", goal = { type = "kill", what = "foe6", n = 1 }, reward = { xp = 30000, gold = 7000, items = { bigpotion = 3 } }, after = "Vey has gone up to Skyreach. Meet them at {next}." },
	vey4 = { name = "Where the Storm Lives", at = { arrive = 7 }, desc = "Aurex, the Storm-Crowned, guards the highest gate in {realm}. Fell it, and the map is done.", goal = { type = "kill", what = "foe7", n = 1 }, reward = { xp = 60000, gold = 12000, items = { heart = 2, bigpotion = 4 } } },
}
for id, q in pairs(WQ) do
	Config.Quests[id] = q
end
for key, w in pairs(Config.Wanderers) do
	Config.Elders[key] = w
end

-- what merchants sell (prices from the browser game where it had them)
Config.Shop = {
	common = { { id = "potion", price = 25 }, { id = "bigpotion", price = 70 }, { id = "dust", price = 8 } },
	Brookhollow = { { id = "sunleaf", price = 12 }, { id = "moonpetal", price = 14 }, { id = "rarcane", price = 140 } },
	Eastmere = { { id = "feather", price = 12 }, { id = "ironore", price = 14 }, { id = "rwind", price = 140 } },
}

-- Markets stock ingredients associated with their own landscape.
local Atlas=require(script.Parent:WaitForChild("Atlas"))
local Book=require(script.Parent:WaitForChild("Spellbook"))
for _,town in ipairs(Atlas.towns) do
	local school=Atlas.school(town)
	local stock=Book.Reagents[school]
	Config.Shop[town.name]={
		{id=stock[1],price=15},
		{id=stock[#stock],price=20},
		{id="r"..school,price=160},
	}
end

function Config.xpToNext(level)
	return require(script.Parent:WaitForChild("Levels")).xpToNext(level)
end

-- The story, one chapter at a time.
Config.Story = {
	{ id = "waking", title = "The Waking", objective = "Reach level 3",
		intro = { "Long ago, the wards of Meadowvale kept the dark out.", "Then, one by one, they went quiet.", "And things came up out of the ground.", "Beneath the Old Tower, a young wizard slept through all of it.", "Until a fairy named Pip decided that was enough sleeping." } },
	{ id = "hollow", title = "Crown Hollow", objective = "Defeat the Hollow King in the south",
		intro = { "To the south lies a hollow where nothing grows.", "Something waits there, wearing a crown." } },
	{ id = "wards", title = "The Wardens", objective = "Free the three Wardens and relight their ward stones (track portals in Map > Gates)",
		intro = { "The King is gone, but the wards are still dark.", "When they failed, the lands round Meadowvale were torn away into six realms of their own.", "Find Rimefang in the Frozen Peaks. Mother Mire and the Bone Tyrant wait in the Mire Below.",
			"The Frost and Moss shrines hold the paths to the Wardens. Free the Wardens, and the stones will remember how to burn." } },
	{ id = "free", title = "Meadowvale", objective = "The wards are lit. The Rift has opened behind Crown Hollow.",
		intro = { "One by one, the old stones remembered how to burn.", "And for the first time in a long time, Meadowvale slept soundly." } },
}

Config.VillagerLines = {
	"The miller swears the wind's been blowing backwards since the wards went out. The miller also swears at the wind.",
	"We used to leave the doors open in summer. Now we leave them open so we can run out faster.",
	"If you pass the standing stones, tell them I'm sorry. I used to climb on them.",
	"My boy wants to be a wizard. I told him to be a baker. Nobody throws fireballs at bakers.",
	"If you see a goat with a bell, he's ours. If he's not wearing the bell, he's someone else's.",
}
Config.NightLines = {
	"Get inside, wizard. The nights are longer than they used to be.",
	"Can't sleep. Every time I close my eyes I hear digging.",
}
Config.ResidentGreet = {
	"Oh! A wizard. In my house. Wipe your feet, at least.",
	"You could knock, you know.",
	"Come in, come in. Mind the rug, it was my mother's.",
	"Shut the door behind you, you're letting the cold in.",
	"If you're here about the chickens, it wasn't me.",
}
Config.ResidentTalk = {
	"Sit if you like. The stool on the left wobbles.",
	"There's soup, but I wouldn't.",
	"Something was on the roof last night. I told myself it was a cat. A very big cat.",
	"The fire's the best part of the day. Don't tell anyone I said that.",
	"Everyone says the wards will come back. I say keep your door shut and your fire lit.",
}
Config.ResidentSleep = { "Mmf... five more minutes...", "Zzz... no, the other turnip...", "(snoring)" }
Config.DrawerFinds = { "A folded letter, never sent. You put it back.", "Socks. Only socks.", "A wooden horse with one leg missing.", "Candle stubs and a lot of string." }

Config.PipTips = {
	"Aim at the three floating lanterns. Light them with Fireball and I’ll teach you Ice Shards.",
	"Freeze a foe with Ice Shards, then hit it with fire before it thaws. The ice shatters for extra damage.",
	"At level 3, follow the star south of Lantern Glade. Win the Starfall trial for a pair of wings.",
	"Rest at the blue waystone to refill your flasks. You’ll return there if you fall.",
	"Your Grimoire holds a hundred spells. Gather glowing plants, defeat monsters and collect runes to study them.",
	"Find the elders in Brookhollow and Eastmere for jobs. Look for the gold diamond when you need a heading.",
}

return Config
