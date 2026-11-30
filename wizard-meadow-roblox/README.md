# Wizard Meadow for Roblox

A Roblox version of Wizard Meadow, written in Luau. The server builds the whole world when the game starts, so there are no models to import.

## Open it

**Quickest:** download `WizardMeadow.rbxlx`, double-click it (or open it from Roblox Studio with File > Open from File), then press **Play**.

If something goes wrong, open **View > Output**. Each part of the game starts on its own, so a failure shows as `[Wizard Meadow] <part> failed: <reason>` while the rest still loads. A working start ends with `[Wizard Meadow] ready`.

**With Rojo:** `rojo serve` in this folder, then connect from the Rojo plugin in Studio. After you change the scripts, `python3 build_place.py` rebuilds the place file.

To keep progress between visits in a published game, turn on **Game Settings > Security > Enable Studio Access to API Services**. Saving to DataStore is wrapped so it fails quietly when that is off.

## Use your game's own models (recommended)

`assets/` holds the browser game's real models, exported straight from it by `tools/export_models.js`:

- `World.glb`: the Old Tower, the windmill and its sails, the well, the ruins, the cottage, four houses (with their furniture inside and an open doorway), the standing stones, trees, a lantern, a signpost and a chest.
- `Monsters.glb`: the imp, the green slime, the frost wolf and the Hollow King (the ones this game uses). `AllMonsters.glb` has all 61 for later.
- `Characters.glb`: four villagers, the elder, the merchant, Pip and the staff with its sleeve and hand.

To bring them in:

1. Open `WizardMeadow.rbxlx` in Roblox Studio.
2. Use **Import 3D** (on the Home or Avatar tab, or File > Import 3D) and pick `World.glb`. Keep the default settings and press **Import**. It appears in Workspace as a model called **World**.
3. Do the same for `Monsters.glb` and `Characters.glb`.
4. Save, then press **Play**.

The game finds the three models wherever they are, sizes every piece exactly as in the browser game, and uses them in place of its own block-built stand-ins: the tower, windmill (its sails turn), well, ruins, stones, trees, lanterns, the village houses (you can still open the door, walk in, sleep, light the fire and search the drawers), the monsters, the villagers and residents, Pip and the staff in your hand. Anything not imported keeps its stand-in.

The models are static: monsters and villagers move and turn, but their legs and arms do not swing as they do in the browser game.

To export again after changing the browser game: splice `tools/export_models.js` into a copy of `wizard-meadow/index.html` just before `window.__wm={`, call `window.__exportModels()` in the page, save the returned files, then run `python3 tools/gen_models.py`.

## What is in it

| | |
|---|---|
| **World** | Meadow terrain inside a ring of hills, a lake, dirt paths, the Old Tower (spawn point), three ward stones, about 170 trees, Crown Hollow with its throne and dead trees, a day and night cycle (20 minutes), and lanterns that light at dusk. |
| **Brookhollow** | Seven houses around a well, and a windmill whose sails you can push. |
| **Houses** | A hinged door that swings open with E, windows, a plank floor, a bed (sleep until morning, or nap), a hearth with a real fire you can put out, a table with two stools you can sit on, drawers to search once a day, a barrel and a rug. |
| **People** | Five villagers who wander the square and gossip. About two in three houses have a resident who sits at the table, warms up by the fire, looks out the window, goes to bed at night, greets you when you walk in and talks when you press E. |
| **Grimoire (K)** | The same book as the browser game: a leather-bound Grimoire of 124 pages that turn, with an endpaper, a title page, contents, "On Learning Spells", and for each of the ten schools a chapter page with its lore, ten spell pages and a page of field notes. Each spell page shows its tier, rank, description, school effect, recharge and power, and what it costs, with Study, Rank up and Equip buttons. |
| **Spells** | All 100 spells from the browser game (exported from it by `tools/gen_spellbook.py`), in 26 forms: bolts, volleys, seekers, thrown spells, beams, chains, breath, novas, auras, summoned spirits and golems, wards, healing, blessings, dashes, leaps, glides, and rune spells (bursts, storms, fields, walls, vortexes, comets, spikes). Each school does its own thing to what it hits: fire burns, frost freezes (frozen foes take 50% more), storms stun, nature roots, poison eats away, earth launches, wind blows back, arcane hits harder, shadow drains life to you, light heals you. Up to five go on your bar; 1 to 5, Q or the wheel switch. |
| **Learning** | You start with Fireball. Glowing reagents grow around the meadow, lake, woods, ward stones and Crown Hollow (walk over them to pick them); monsters drop parts and arcane dust; cleared camps leave runes. Study takes real time while you play. Each level gives a skill point to rank a spell up, to rank 5. |
| **Monsters** | Imps that throw fire, slimes that lunge, wolves in packs, and the Hollow King, who slams the ground, summons imps and throws a spread of fire. Camps refill after they are cleared. |
| **Progress** | Levels, XP, gold and the story chapter, saved with DataStore. |
| **Story** | The Waking (reach level 3), Crown Hollow (defeat the King), The Wards (hold E at each of the three stones) and an ending. Each chapter has a cutscene with the camera flying over the world. |
| **Loading** | A custom loading screen: a night sky with twinkling stars, the tower's lit window on the horizon, a turning gold rune, a progress bar that follows the server as it builds the world, lines like "Building Brookhollow, door by door..." and rotating tips. |
| **Look** | Future lighting (set on the place), soft warm shadows, gentle depth of field, meadow-green terrain, clear reflective water, and a mix of round oaks and tall pines. |
| **Feel** | A title screen with New game and Continue, forced first person, a staff in your hand whose orb takes the colour of the chosen spell (it bobs as you walk and kicks when you cast), a crosshair, a turning round minimap, Pip floating in view, red "[E] ..." prompts, and an opening cutscene where a ward's light dies, imps crawl out, and your eyes open. |
| **Detail** | Ruins and a ring of standing stones by the tower, your cottage and a fenced farm, flower patches, rocks, bushes, signposts, a market stall, crates and barrels, clouds and animated grass. |
| **Screen** | Health, XP and gold, the spell bar with cooldowns, the current objective, banners and a message feed, cutscene letterboxing, and Pip, a fairy at your shoulder who teaches the controls. |

## Files

- `src/shared/Spellbook.luau`: the 100 spells, ten schools, items and book pages, generated from the browser game by `tools/gen_spellbook.py` (data in `tools/data/spells.json`).
- `src/shared/Config.luau`: spells, monsters, the story, dialogue and where things are.
- `src/server/Main.server.luau`: starts everything.
- `src/server/Modules/`: `World`, `Houses`, `NPC`, `Enemies`, `Spells` (all 26 spell forms), `Magic` (your Grimoire, reagents and drops), `Progress`, `Story`, `Net` (remote events) and `Util`.
- `src/first/Loading.client.luau`: the loading screen (ReplicatedFirst).
- `src/client/Client.client.luau`: controls, spells, Pip, speech bubbles and the story on your screen.
- `src/client/Modules/`: `HUD` (the screen), `Grimoire` (the book), `Cutscene`, `Title`, `Viewmodel` (the staff), `Fairy` (Pip), `Minimap` and `Prompts`.
