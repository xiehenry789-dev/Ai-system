# Wizard Meadow for Roblox

A Roblox version of Wizard Meadow, written in Luau. The server builds the whole world when the game starts, so there are no models to import.

## Open it

**Quickest:** download `WizardMeadow.rbxlx`, double-click it (or open it from Roblox Studio with File > Open from File), then press **Play**.

If something goes wrong, open **View > Output**. Each part of the game starts on its own, so a failure shows as `[Wizard Meadow] <part> failed: <reason>` while the rest still loads. A working start ends with `[Wizard Meadow] ready`.

**With Rojo:** `rojo serve` in this folder, then connect from the Rojo plugin in Studio. After you change the scripts, `python3 build_place.py` rebuilds the place file.

To keep progress between visits in a published game, turn on **Game Settings > Security > Enable Studio Access to API Services**. Saving to DataStore is wrapped so it fails quietly when that is off.

## Levels 1 to 1000

Everything that grows with level is in `src/shared/Levels.luau`, so it stays in step:
- **Experience**: about 6 even-level kills a level at the start, slowly rising to about 26 near level 1000. Monsters give experience and gold by their level (guardians 15 times over, the King 10); treasure chests give more in stronger realms.
- **You**: health and spell power grow 6% of their level-1 value with every level (level 1000: about 61 times).
- **Monsters**: every one has a level (shown over its head, in grey, green, white, orange or red by how dangerous it is to you, with a skull when it is far above you) and its health and damage follow it. Meadowvale's creatures are levels 1-30; each realm's camps spread over its band; each guardian is the strongest thing in its realm (up to level 1000 in Skyreach). The Rift's waves match the strongest wizard there and keep climbing.
- **Spells**: each of the 100 can be learned from a level: the first tier from 1 to 45, then 50-220, 230-450, 460-700 and 710-950. Spells rank up to 10 (each rank 20% stronger and 5% quicker, and each needs 10 more levels); the Grimoire shows the level for each.
- **Achievements** for levels 10, 50, 100, 250, 500 and 1000.

## The realms

The world is the browser game's, torn into six realms. Meadowvale (the tower, Brookhollow, Eastmere, the lake, Crown Hollow) is a floating island in the middle of everything. Round its rim stand six portal arches, each facing out towards its realm, with its name and the level it asks for. Each realm is two neighbouring biomes of the browser game joined into one land:

| Realm | Lands | Kind | Level |
|---|---|---|---|
| The Frozen Peaks | Frostpeak Tundra and Prism Peaks | floating | 25 (monsters 25-130) |
| The Mire Below | Mirefen Swamp and the Gloamwood | a cavern under a ceiling of rock, lit by glowing crystals | 100 (100-260) |
| The Wild South | Sunscorch Desert and the Verdant Wilds | floating | 220 (220-420) |
| The Burning Lands | Ember Wastes and Redrock Canyon | floating | 380 (380-600) |
| The Far Shore | Coral Coast and the Fungal Deep | floating | 550 (550-800) |
| Skyreach | Skyreach Highlands and the Obsidian Caldera | high above the clouds | 750 (750-1000) |

Each realm keeps the browser game's ground, scenery, villages, camps, guardians, chests and reagents. Stepping into one changes the air, and each land in it has its own weather (snow, embers, blowing sand, spores, fireflies, mist...). A portal home waits where you arrive, with a waystone beside it; falling off the edge of a realm, the void throws you back. There are seven waystones: the Meadow Crossing and one per realm. The map (M) shows every realm where it once lay, with the portals and where you are.

The realms are worked out in `tools/gen_world.py` (which realm each point belongs to, and each realm's offset); `Shared/Ground` maps any point back to the browser game's own world, and `Server/Modules/Land` builds the islands and caverns.

The land and everything on it come from the browser game (its metres x 3 = studs):

- **The land** (`src/shared/Ground.luau`, `src/server/Modules/Land.luau`): the same height formula as the browser game, so the meadow, the twelve biomes round it (Frostpeak Tundra, Ember Wastes, Sunscorch Desert, Mirefen Swamp, Prism Peaks, Redrock Canyon, Verdant Wilds, Gloamwood, Skyreach Highlands, Obsidian Caldera with Mount Cinder, Coral Coast, Fungal Deep), the lake, the swamp's pools, the sea and the mountains at the edge all match. The meadow is built before you spawn; the rest fills in while you play.
- **Buildings** (`src/server/Modules/Blocks.luau`): every block the browser game builds its houses, keeps, temples, forts, camps and ruins from, as parts you cannot walk through.
- **Scenery** (`src/shared/WorldShapes.luau`, built by `Blocks.buildShapes`): every other static thing (trees, rocks, cacti, crystals, giant mushrooms, stalls, fences, lairs and so on) as simple shapes made of ordinary parts; merged models are split back into the pieces they were made of.
- **Places** (`src/shared/WorldData.luau`): 10 villages, 42 houses, 39 monster camps with their crews, 12 land guardians, 24 waystones, 58 lanterns, 517 reagent spots, lore, lava pools and the paths.

To update after changing the browser game, splice `tools/export_world.js` into a copy of `wizard-meadow/index.html` before `window.__wm={`, save the string from `window.__exportWorld()` as `assets/world.json`, and run `python3 tools/gen_world.py`.

## Your game's own models, built in

The browser game's real models are packed inside the place file (`src/shared/Looks/`), so there is nothing to import. When you play, each player's game builds them with Roblox's EditableMesh: the Old Tower, the windmill and its turning sails, the well, the ruins, the standing stones, the village houses (with their own furniture inside), the trees, the lanterns, the slime, wolf and Hollow King, the villagers and residents, Pip and the staff in your hand.

Under each one the server also builds a simple stand-in out of parts. Your game hides the stand-in once the original model appears; if a model cannot be built, its stand-in stays, so nothing goes missing. Collisions, doors and prompts come from the stand-ins, so they work either way.

This works in Studio straight away. Before publishing, check Game Settings > Security in case Roblox asks you to allow mesh and image APIs for your experience.

Every monster has its own chunky, toy-like design (`tools/creatures.js`): big heads and big shiny eyes, thick legs with paws and ivory claws, horns, back spikes, manes, shells, two-tone bellies and feathered or leathery wings. There are wolves and hounds, lizards and gators, griffins, stone and crystal golems, goblins and ogres, skeleton knights, mummies, walking trees and mushrooms, spiders, scorpions, crabs and beetles, slimes, wisps, hooded ghosts, bats, vultures and sand serpents, and each great guardian is a bigger, fiercer version of its kind. Each is sized to the monster it replaced, so fights play the same.

**Faceted monster meshes (optional, one import).** Out of the box the monsters are built from parts. For the full low-poly look, import the sculpted meshes: each moving part is one blended, faceted surface (`tools/sculpt.js` melts its shapes together with smooth joins and cuts it into flat facets), with crisp claws, horns, teeth and eyes, coloured from one painted palette. Import `assets/WizardMonsters.glb` once: in Studio, Avatar tab > Import 3D, pick the file, import it, then drag the imported model into ReplicatedStorage and rename it `MonsterMeshes`. The game finds it by itself and dresses every monster in those meshes (glowing eyes, cores and halos stay neon). Take it out to go back to the parts. To change the designs, edit `tools/creatures.js` and run `node tools/gen_creatures.js <three's node_modules>`, `python3 tools/gen_models.py` and `node tools/make_monster_meshes.js <three's node_modules>` (add `preview.png name,name,...` to render a picture instead).

Monsters and villagers are built from ordinary Roblox parts (balls, blocks, cylinders, cones), shape for shape (`src/shared/Shapes.luau`), so they show on every computer; they are rigs of the browser game's parts (body, head, legs, arms, wings, tails, jaws, rings) and animated on each player's screen (`client/Modules/MonsterRig`): legs stride with their speed, wings beat, tails ripple, jaws bite, arms rise to strike and slam, and they lean, bob and flinch when hit. Every attack has a wind-up you can see (rearing back, arms raised, crouched to pounce, jaws wide) before it lands, so you can step out of it. Standing about they breathe and look round; flyers bank into turns; the dying keel over, sink and fade; new ones fade in. Villagers, elders and merchants are rigs too, and walk with swinging arms.

To update the models after changing the browser game: splice `tools/export_models.js` into a copy of `wizard-meadow/index.html` just before `window.__wm={`, call `window.__exportModels()` in the page and save `raw` as `assets/raw.json` (and the report as `assets/models.json`), then run `python3 tools/gen_models.py` and `python3 tools/gen_looks.py`. The `.glb` files in `assets/` are the same models, for anyone who prefers Studio's 3D importer.

## The hard road

The wilds are meant to feel dangerous and worth it, in the spirit of a dark-fantasy open world (everything here is this game's own):

- **Rest** at a waystone or at a resting fire (by every fort gate and at the threshold of every great foe's arena). Resting heals you, refills your flasks and makes it the place you rise again when you fall.
- **Flasks** (R, or D-pad up) heal half your health. You start with 3; you get one more for every two land guardians, and one for every great foe the first time you fell it (up to 12). The count is by your health bar.
- **Dodge roll** (C or Left Ctrl, B on a gamepad): a quick roll the way you are moving (or a hop back if you are standing still). For a moment in the roll nothing can touch you, so you can roll through a blow. It costs stamina (the green bar under your health), which comes back when you stop rolling.
- **Falling**: "YOU HAVE FALLEN". The gold you carried stays where you fell, glowing; reach it and press E to take it back. Fall again first and it is gone. (Leaving the game never costs it.)
- **Ruins** in every realm, built from that realm's stone (cobblestone, slate, sandstone, basalt, marble): walled forts with four towers you can climb by the stairs inside, a keep and a hoard; crypts with pillared porches and a tomb; lone watchtowers with a cache at the top; fallen colossi; broken colonnades; standing-stone circles. Most are guarded by the realm's own monsters; every one has something worth finding. About 50 in all.
- **Great foes**: one in each realm, in a ring of broken pillars and fires behind a wall of mist. Walk through the mist and it closes behind you; its name comes up across the screen and its bar along the bottom. They mark the ground before they strike (circles that fill and burst, a ring all round them, a line along the ground), so you can roll through or get clear. At half health they rage: faster, harder, more often. If you fall, it goes back to the middle, whole again. Felling one is worth a fortune, and an extra flask the first time: Gorrowmaw the Rootbound (Meadowvale), Isveil the Frost That Remembers, the Drowned Abbot, Khepra Mother of Dunes, Ignavar the Furnace Knight, Orrin Deepcrown and Aurex the Storm-Crowned.
- **Wanderers**: four people met out in the ruins, each with a story of four jobs that moves across the realms: Seris the Ashen Pilgrim, Brother Oswin the lantern-keeper, Captain Hadria of the Broken Banner and Vey the Cartographer. They turn up where their story has taken them (they tell you where to look next); jobs send you to find places, clear out monsters, bring things or fell great foes. The jobs you are on, and where they send you, are listed under the minimap.

Monsters, people and scenery use real materials for what they are made of: stone golems are slate, knights' armour is metal, ice is ice, crystals are glass, fur is fabric, bark is wood. Their shapes are fitted to the browser game's own pieces, turned the way each piece lies, so legs, tails, branches and horns come out as angled limbs rather than lumps.

## What is in it

| | |
|---|---|
| **World** | Meadowvale, a floating island, and twelve realms through the portals on its rim (see The realms above). A day and night cycle (20 minutes), and lanterns that light at dusk. |
| **Spells** (feel) | Every shot flies dead straight and fast, drawn by your own game: glowing cores with trails and sparks, explosions with a flash, a shockwave, smoke, flying debris and scorch marks, a shake when it goes off near you, crackling lightning, beams, breath, spinning rune circles, monsters that flash white when hit with the damage popping out, and sounds. |
| **Using things** | Look at something you can use: it is outlined and "[E] ..." appears under the crosshair; E (X on a gamepad) uses it. 107 treasure chests hidden across the realms. |
| **World map (M)** | The whole land drawn from its heights and biomes, with every village, camp (and its level), guardian, waystone and landmark, and you. Scroll to zoom, drag to move. |
| **Waystones** | One by each realm's arrival point and Meadow Crossing. Rest at one to attune, heal and refill your flasks; then click it on the map to travel there. |
| **Villages** | Brookhollow, Eastmere, Hearthmoor, Sandhaven, Redrock, Verdance, Highwatch, Cinderholm, Saltmere and Sporewick, each with its own houses, villagers and a merchant; Brookhollow and Eastmere have elders with jobs. |
| **Houses** | A hinged door that swings open with E, windows, a plank floor, a bed (sleep until morning, or nap), a hearth with a real fire you can put out, a table with two stools you can sit on, drawers to search once a day, a barrel and a rug. |
| **People** | Five villagers who wander the square and gossip. About two in three houses have a resident who sits at the table, warms up by the fire, looks out the window, goes to bed at night, greets you when you walk in and talks when you press E. |
| **Grimoire (K)** | The same book as the browser game: a leather-bound Grimoire of 124 pages that turn, with an endpaper, a title page, contents, "On Learning Spells", and for each of the ten schools a chapter page with its lore, ten spell pages and a page of field notes. Each spell page shows its tier, rank, description, school effect, recharge and power, and what it costs, with Study, Rank up and Equip buttons. |
| **Spells** | All 100 spells from the browser game (exported from it by `tools/gen_spellbook.py`), in 26 forms: bolts, volleys, seekers, thrown spells, beams, chains, breath, novas, auras, summoned spirits and golems, wards, healing, blessings, dashes, leaps, glides, and rune spells (bursts, storms, fields, walls, vortexes, comets, spikes). Each school does its own thing to what it hits: fire burns, frost freezes (frozen foes take 50% more), storms stun, nature roots, poison eats away, earth launches, wind blows back, arcane hits harder, shadow drains life to you, light heals you. Up to five go on your bar; 1 to 5, Q or the wheel switch. |
| **Learning** | You start with Fireball. Glowing reagents grow around the meadow, lake, woods, ward stones and Crown Hollow (walk over them to pick them); monsters drop parts and arcane dust; cleared camps leave runes. Study takes real time while you play. Each level gives a skill point to rank a spell up, to rank 5. |
| **Progress** | Levels, XP, gold and the story chapter, saved with DataStore. |
| **Monsters** | 44 kinds from the browser game, each wearing its own model and fighting its own way, in all 39 of its camps with the same crews (frost wolves and ice golems at Frost Keep, mummies and scorpions at the Sunken Temple, magma golems at the Ember Forge, bandits and basilisks at the Bandit Fort, griffins at the Griffon Roost, nagas and sea brutes at the Sunken Wreck, and so on), plus bands roaming the meadow. No imps: other monsters take their places. They mind their own business, ambling round their camp, until you hit one (then its whole camp comes for you) or walk right up to them; a red "!" shows when one notices you, and they give up and go home if you get far enough away. Camps wake when you come near and refill after they are cleared; every camp has a chest. |
| **Guardians** | All twelve of the browser game's land guardians, one per biome, in their lairs. Rimefang, Mother Mire and the Bone Tyrant are the three Wardens of the story, each holding a ward stone dark; the other nine (Pyraxis, Sekhmara, the Prism Warden, Kharr, Elder Thornwood, Stormbeak, Ashmaw, Kragmaw and the Sporemother) are there to be found. |
| **Merchants** | Potions, dust, reagents and runes. Press H to drink a potion. |
| **Living world** | Weather comes and goes: clear, cloudy, rain and storms with lightning. Read signposts to set a waypoint. Light or put out lanterns. Shake trees (sometimes an apple falls). Pick flowers and give them to villagers. |
| **Story and endgame** | The Waking, Crown Hollow, The Wardens (free them and relight their stones) and Meadowvale. 16 notes of the browser game's hidden story lie around the world and fill the Journal in your Grimoire. 23 achievements. After the story, the Rift opens behind Crown Hollow: waves of monsters, more each time, with rewards and your best wave saved. |
| **Story** | The Waking (reach level 3), Crown Hollow (defeat the King), The Wards (hold E at each of the three stones) and an ending. Each chapter has a cutscene with the camera flying over the world. |
| **Loading** | A custom loading screen: a night sky with twinkling stars, the tower's lit window on the horizon, a turning gold rune, a progress bar that follows the server as it builds the world, lines like "Building Brookhollow, door by door..." and rotating tips. |
| **Look** | Future lighting (set on the place), soft warm shadows, gentle depth of field, each biome's own ground colour, clear reflective water, and the browser game's own trees and scenery. |
| **Feel** | A title screen with New game and Continue, forced first person, the browser game's own staff held low on the right, with its bob, turn sway, wind-up, thrust and recoil when you cast, and an orb that pulses and flares in the colour of the chosen spell; the browser game's movement (walk 4.3 m/s, Shift to run, its jump height and gravity, head bob, a dip when you land and a kick when you cast); hold the mouse to keep casting; a ring on the ground shows where area spells land, a crosshair, a turning round minimap, Pip floating in view, red "[E] ..." prompts, and an opening cutscene where a ward's light dies, imps crawl out, and your eyes open. |
| **Detail** | Ruins and a ring of standing stones by the tower, your cottage, flower patches, signposts, clouds and animated grass; everything else the browser game has. |
| **Screen** | A big health bar (it shows what you just lost), an XP bar with your level in a badge that pops "+XP" and flashes when you level up, gold and potions, Book / Bag / Map buttons (hold Left Alt to click them, or press K, B, M), a bag (B) of everything you carry in tabs (potions, reagents, runes), with descriptions and click-to-drink potions, the spell bar with cooldowns, the current objective, banners and a message feed, cutscene letterboxing, and Pip, a fairy at your shoulder who teaches the controls. |

## Files

- `src/shared/Spellbook.luau`: the 100 spells, ten schools, items and book pages, generated from the browser game by `tools/gen_spellbook.py` (data in `tools/data/spells.json`).
- `src/shared/Config.luau`: spells, monsters, the story, dialogue and where things are.
- `src/server/Main.server.luau`: starts everything.
- `src/shared/WorldData.luau`, `WorldPieces.luau`, `Ground.luau`: the browser game's world (see above).
- `src/server/Modules/`: `World`, `Land` (terrain), `Blocks` (buildings), `Waystones`, `Houses`, `NPC`, `Enemies`, `Rest` (resting, flasks, the roll, dropped gold), `Ruins` (ruins, great foes and their arenas), `Spells` (all 26 spell forms), `Magic` (your Grimoire, reagents and drops), `Progress`, `Story`, `Net` (remote events) and `Util`.
- `src/first/Loading.client.luau`: the loading screen (ReplicatedFirst).
- `src/client/Client.client.luau`: controls, spells, Pip, speech bubbles and the story on your screen.
- `src/client/Modules/`: `HUD` (the screen), `Trials` (the roll, flasks, stamina, the great foe's bar and the big words), `Grimoire` (the book), `Cutscene`, `Title`, `Movement` (walking, running, jumping and the camera bob), `LandView` (the scenery), `WorldMap` (M), `Biomes` (land names and air), `Viewmodel` (the staff), `Fairy` (Pip), `Minimap` and `Prompts`.

## Testing without Studio

`tools/sim/` is a small Lua interpreter with a stand-in for Roblox (instances checked against Roblox's API list, remotes, tweens, terrain, EditableMesh and so on). `node tools/sim/drive.js` boots the place like a server with one player, presses New game, casts, uses every prompt in the world, opens the map and travels, wakes every camp and guardian, fights, dies and respawns, and prints every error with its line. It needs `tools/sim/api.json` (Roblox's API dump: `curl -o tools/sim/api.json https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Mini-API-Dump.json`) and the `luaparse` npm package. It cannot pause long loops the way Roblox does, so loops that wait forever are cut short; everything else runs as written.
