-- Wizard Meadow: everything the server and the players' clients both need to know.
-- Distances are in studs (a Roblox character is about 5 studs tall).

local Config = {}

-- Where things are (the server builds them here; cutscenes on the client fly to them)
Config.Places = {
	tower = Vector3.new(0, 0, 0),
	village = Vector3.new(240, 0, 60),
	hollow = Vector3.new(-30, 0, -420),
	lake = Vector3.new(-200, 0, 150),
	wards = { Vector3.new(90, 0, -110), Vector3.new(-160, 0, -40), Vector3.new(120, 0, 230) },
	cottage = Vector3.new(-46, 0, 40),
	ruins = Vector3.new(-60, 0, -10),
	stones = Vector3.new(30, 0, 70),
	impCamps = {},
}
for i = 1, 4 do
	local a = i / 4 * math.pi * 2 + 0.6
	Config.Places.impCamps[i] = Vector3.new(math.cos(a) * 110, 0, math.sin(a) * 110)
end

-- Spells unlock as you level up. Number keys pick them; click (or tap) casts at the point you aim at.
Config.Spells = {
	{ id = "fireball", name = "Fireball", level = 1, cooldown = 0.6, damage = 24, radius = 7,
		color = Color3.fromRGB(255, 140, 50), desc = "A ball of fire that bursts on impact." },
	{ id = "frost", name = "Frost Nova", level = 2, cooldown = 6, damage = 14, radius = 20, freeze = 3,
		color = Color3.fromRGB(140, 210, 255), desc = "Freezes everything around you for a moment." },
	{ id = "lightning", name = "Lightning", level = 3, cooldown = 2.5, damage = 42, radius = 9, chain = 2,
		color = Color3.fromRGB(255, 240, 140), desc = "Calls a bolt down where you aim; it jumps to two more foes." },
	{ id = "mend", name = "Mend", level = 4, cooldown = 12, heal = 55,
		color = Color3.fromRGB(140, 255, 160), desc = "Knits your wounds closed." },
	{ id = "meteor", name = "Meteor", level = 6, cooldown = 10, damage = 95, radius = 22,
		color = Color3.fromRGB(255, 90, 40), desc = "Pulls a burning stone out of the sky." },
}

Config.SpellById = {}
for i, s in ipairs(Config.Spells) do
	s.index = i
	Config.SpellById[s.id] = s
end

-- Every creature fights differently: imps lob fire, slimes lunge, wolves hunt in packs, the King does everything.
Config.Enemies = {
	imp = { name = "Imp", hp = 45, damage = 7, speed = 15, xp = 14, gold = { 1, 3 }, range = 5, aggro = 75, throws = true },
	slime = { name = "Bog Slime", hp = 70, damage = 10, speed = 10, xp = 18, gold = { 1, 4 }, range = 6, aggro = 60, lunges = true },
	wolf = { name = "Hollow Wolf", hp = 60, damage = 9, speed = 22, xp = 20, gold = { 2, 4 }, range = 6, aggro = 90 },
	king = { name = "The Hollow King", hp = 1600, damage = 22, speed = 13, xp = 450, gold = { 80, 120 }, range = 12, aggro = 110, boss = true },
}

function Config.xpToNext(level)
	return 40 + (level - 1) * 35
end

-- The story, one chapter at a time.
Config.Story = {
	{ id = "waking", title = "The Waking", objective = "Reach level 3",
		intro = { "Long ago, the wards of Meadowvale kept the dark out.", "Then, one by one, they went quiet.", "And things came up out of the ground.", "Beneath the Old Tower, a young wizard slept through all of it.", "Until a fairy named Pip decided that was enough sleeping." } },
	{ id = "hollow", title = "Crown Hollow", objective = "Defeat the Hollow King in the south",
		intro = { "To the south lies a hollow where nothing grows.", "Something waits there, wearing a crown." } },
	{ id = "wards", title = "The Wards", objective = "Relight the three ward stones",
		intro = { "The King is gone, but the wards are still dark.", "Three stones. Three lights. Then the meadow can sleep." } },
	{ id = "free", title = "Meadowvale", objective = "The wards are lit. The meadow is yours to wander.",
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
	"Right. Staff, wizard, meadow full of monsters. Let's start with the basics.",
	"Move with WASD and look around with the mouse. Space jumps.",
	"Click to throw a Fireball at the little circle in the middle. On a phone, tap the spot.",
	"More spells unlock as you level up. Press 1 to 5, Q, or scroll the wheel to switch.",
	"When a prompt appears, press E: doors, beds, people, wells, all sorts.",
	"Our first job: reach level 3. The imps around the tower will help with that. Unwillingly.",
}

return Config
