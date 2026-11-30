# Wizard Meadow for Roblox

A Roblox version of Wizard Meadow, written in Luau. The server builds the whole world when the game starts, so there are no models to import.

## Open it

**Quickest:** download `WizardMeadow.rbxlx`, double-click it (or open it from Roblox Studio with File > Open from File), then press **Play**.

If something goes wrong, open **View > Output**. Each part of the game starts on its own, so a failure shows as `[Wizard Meadow] <part> failed: <reason>` while the rest still loads. A working start ends with `[Wizard Meadow] ready`.

**With Rojo:** `rojo serve` in this folder, then connect from the Rojo plugin in Studio. After you change the scripts, `python3 build_place.py` rebuilds the place file.

To keep progress between visits in a published game, turn on **Game Settings > Security > Enable Studio Access to API Services**. Saving to DataStore is wrapped so it fails quietly when that is off.

## What is in it

| | |
|---|---|
| **World** | Meadow terrain inside a ring of hills, a lake, dirt paths, the Old Tower (spawn point), three ward stones, about 170 trees, Crown Hollow with its throne and dead trees, a day and night cycle (20 minutes), and lanterns that light at dusk. |
| **Brookhollow** | Seven houses around a well, and a windmill whose sails you can push. |
| **Houses** | A hinged door that swings open with E, windows, a plank floor, a bed (sleep until morning, or nap), a hearth with a real fire you can put out, a table with two stools you can sit on, drawers to search once a day, a barrel and a rug. |
| **People** | Five villagers who wander the square and gossip. About two in three houses have a resident who sits at the table, warms up by the fire, looks out the window, goes to bed at night, greets you when you walk in and talks when you press E. |
| **Spells** | Fireball (level 1), Frost Nova (2), Lightning, which chains to two more foes (3), Mend (4) and Meteor (6). Press 1 to 5 to choose, then click to cast. On a phone, tap where to cast; on a gamepad, use R2 and the D-pad. Damage is worked out on the server. |
| **Monsters** | Imps that throw fire, slimes that lunge, wolves in packs, and the Hollow King, who slams the ground, summons imps and throws a spread of fire. Camps refill after they are cleared. |
| **Progress** | Levels, XP, gold and the story chapter, saved with DataStore. |
| **Story** | The Waking (reach level 3), Crown Hollow (defeat the King), The Wards (hold E at each of the three stones) and an ending. Each chapter has a cutscene with the camera flying over the world. |
| **Loading** | A custom loading screen: a night sky with twinkling stars, the tower's lit window on the horizon, a turning gold rune, a progress bar that follows the server as it builds the world, lines like "Building Brookhollow, door by door..." and rotating tips. |
| **Look** | Future lighting (set on the place), soft warm shadows, gentle depth of field, meadow-green terrain, clear reflective water, and a mix of round oaks and tall pines. |
| **Feel** | A title screen with New game and Continue, forced first person, a staff in your hand whose orb takes the colour of the chosen spell (it bobs as you walk and kicks when you cast), a crosshair, a turning round minimap, Pip floating in view, red "[E] ..." prompts, and an opening cutscene where a ward's light dies, imps crawl out, and your eyes open. |
| **Detail** | Ruins and a ring of standing stones by the tower, your cottage and a fenced farm, flower patches, rocks, bushes, signposts, a market stall, crates and barrels, clouds and animated grass. |
| **Screen** | Health, XP and gold, the spell bar with cooldowns, the current objective, banners and a message feed, cutscene letterboxing, and Pip, a fairy at your shoulder who teaches the controls. |

## Files

- `src/shared/Config.luau`: spells, monsters, the story, dialogue and where things are.
- `src/server/Main.server.luau`: starts everything.
- `src/server/Modules/`: `World`, `Houses`, `NPC`, `Enemies`, `Spells`, `Progress`, `Story`, `Net` (remote events) and `Util`.
- `src/first/Loading.client.luau`: the loading screen (ReplicatedFirst).
- `src/client/Client.client.luau`: controls, spells, Pip, speech bubbles and the story on your screen.
- `src/client/Modules/`: `HUD` (the screen) and `Cutscene`.
