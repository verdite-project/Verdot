# Verdot build loop

Working state of the loop that builds Verdot. Read this first each round; update "Progress" before ending one.

**Runs until 2026-12-23 11:00 local time** (owner): do not stop before then. If every step under "Second plan" is done
earlier, go on making both games' mods more capable. Check `date` each round; start nothing after 10:30 that cannot be tested
and committed by 11:00. Then a final report, with what is unfinished.

## Second plan (owner, 2026-12-23): mods limited by what people can make, not by the games' tables

Goal: both games' mods far more capable, up to **total conversions** (a whole new game on either engine). So each step must
let a mod replace everything of its kind, not only add to it. Projects and script classes stay separate per game.

Each step ships with an example mod, tests, and a check that old saves and existing mods still work.

1. [x] Zeptar: names instead of slots. `my-mod/moon_blade`; the game gives numbers at the start, as Holyland's
       `port/content.h` does. Saves hold names and load without the mod. Mods that use numbers keep working.
2. [x] Zeptar: bigger tables. [x] items 11 new -> 3776 (PR #152); [x] creature types an area 16 -> 64, creatures in play
       64 -> 256 (PR #154; about 2 ms of a frame's 50 with all 256); [x] items lying in an area 28 -> 176 of the mods' beside
       the disc's, objects 240 -> 1024 (PR #155); [x] new areas 10 -> 152 by name, linked by warps (`leads_to`), PR
       #156; [x] new magic 0 -> 256 (PR #157).
3. [x] Zeptar: [x] own new-game start (PR #158); [x] story events, dialogue, shops and creatures with a mind of their own, without
       code (`story.json`, PR #159); [x] several lights an area, and the disc's areas in another light (PR #160); [x] existing maps reshaped (#161).
4. [x] [x] Holyland's scripts up to Zeptar's: menus with choices, texts on the screen, warps, sounds, story flags, player stats,
       settings and keys (Holyland PR #379); [x] more than 31 new magics (799, PR #380); [x] the stories without code
       (`story.json`) for Holyland too (PR #382).
5. [x] Both: [x] quests with a journal (Zeptar #162, Holyland #382); [x] sounds and music (#163, #383); [x] films (#164, #384);
       [x] the title, the logos, the opening and the ending (#165, #385); [x] a total conversion as an example,
       `modding/examples/whole_game` (#166, Holyland #386): Zeptar's "The Drowned Bell", Holyland's "The Keeper's Lamp".
       [x] new player abilities: pace, push, leap (#167, #387); [x] own menus: pictures on the screen, the HUD hidden, menus that
       hold the game (#168, #388); [x] own spell looks: Zeptar's shots in scripts' hands (#169), Holyland's own effects (#389);
       [x] mods' magic learned, held and saved in Holyland (#390; Zeptar has it from rings since #157); [x] equipment that does
       things: told when it is put on, worn by scripts, ailments given and cured (#170, #391).
6. [ ] What is left to make more capable:
     - [x] Zeptar's creature book has pages for new kinds (#171), with the page in Verdot's Inspector.
     - [x] Scripts and stories bring enemies in where they say (Holyland #392; Zeptar #172, with `player.launch` too).
     - [ ] Own models for Zeptar's magic from glTF (`feat/shot-models`): made; its sanitizer suite is to be read.
     - [ ] Holyland's objects moved by scripts (`feat/moving-objects`): made; the full suites of both builds are to be run.
     - [ ] The same for Zeptar's objects: not begun. `position` set far away leaves an object in its old block, so it is not seen there.
     - [-] More than four kinds' sounds at a time: no. The PlayStation's sound chip names places in its memory with 16 bits, eight
       bytes apart, so 512 KB is all there can be without another chip; kinds past the fourth are loaded again when they are heard.
     - [ ] An equal of Holyland's `show_effect` for Zeptar.

Known sizes (Zeptar, decomp/include/game/world/vis.h and item/item_ids.h): 314 item types, `types[16]` and `entries[64]` of
creatures, 240 objects, 64 ground items, 512 blocks, 64 lights; the save has 316 bytes of item counts.

### Step 1 and 2, items: what the survey found, and the design

- What an item is hangs on its number. Under 266 (`ITEM_CUNES`): worn or wielded, collected once a game (`collected_bits`),
  listed by the equip and shop pages. 268 on: used from the use page (`use_item.c:210`). 266: money. 310 to 313: special.
  So numbers from 314 need a question, not a range: `item_is_gear(id)` in the decomp in place of each `< ITEM_CUNES`, which
  for retail is that same comparison. A mod's item is what the item it is a copy of is.
- Places: `core/main.c` 180-225, `item_counts.c`, `ground_item.c` 40-82 and 140, `equip.c:402`, `equip_info.c` 169-183,
  `shop.c` 107 and 133, `arrange_icons.c` 82-113, `arrange_list.c` 107-138 and 297-311, `use_item.c:210`,
  `creature_damage.c:92`, `save_data.c` 164-192 and 359-387, area shops 452, 462, 472, `game/st_automap.c`, `game/st_stats.c`.
- `ITEM_TYPES` stays 314 for the save's layout and the retail build. The port's tables are longer by a number of their own;
  `ItemCount counts[]`, `types[]`, `placed_bits`, `collected_bits` grow. `offsetof(ItemTable, entries)` is checked in every
  build (KF_LAYOUT): make it KF_RETAIL_LAYOUT. Assembler or VS.EXE that uses these offsets must not see the longer ones.
- **`model` and `icon` of ItemType are bytes**, and `model_slots` has 128: thousands of items also need more models and
  icons. A mod's item keeps its model and icon in a table of the port's, asked for where the byte is read.
- The save's own part keeps the disc's 314. A mod's items (count, in the bag, durability, collected, worn, lying about) go in
  the mods' part of the save by name; without the mod they are kept there and not shown.
- To write first: `port/include/port/content.h` (names to numbers, after Holyland's), then its test, then the game's side.

### Creatures, as built

- Zeptar's `port/include/port/area_room.h` (how many, what a save keeps, names), `game/st_area_room.c`, `port/mods/
  {new_creatures,kept_things,keys}.hpp`; the decomp's sizes come from `kf/lib/port_area_room.h` (retail's by default).
- Added creatures are numbers 64 to 255 of an area, kinds 16 to 63. Saves keep the dead by mod, area and `id`. Ground items and
  objects can go the same way: `PortThingKind` and the table of names in `kept_things.cpp` each get an entry.
- In the editor a kind from another area is a new kind in `shared.json`, shown under Items and Kinds > Creatures.
- Left: the creature book has no entries of their own for new kinds; only four kinds' sounds fit at a time.

### Areas, as built

- An area of a mod's has a name; the game gives it a number from 100 to 251 at each start (`port/mods/new_areas.hpp`). Its FDAT members
  are `number * 10 + n`, past the disc's. Saves, the map's file and kept things say its name.
- 255 (AREA_KEEP) is an "area" the game passes about: `AREA_IS_SHOP` must be true for it, as `>= 44` was.
- In the editor `Area.id()` is a name or a number; every named one starts from one exported empty area (100).

### Magic, as built

- A mod's magic has a number from 256 on in `viewer.equipment` (u16). `StEffect.kind`, `magic_ids` and `shot_magic` are bytes: they
  keep the number of the disc's magic it is a copy of; `game/st_magic.c` keeps which it is for each hand and each effect.
- Of its own: definition, names, tint, model, pictures and sounds (`magic/<name>/`), script. How it flies is its like's.
- A ring gives 12 at most, the status page's cells. In the editor its own model must still be made by hand.

### Story, as built

- `story.json` is told by GDScript in Verdot: `api/story_words.gd` (all there is, as tables), `story_file.gd` (reads and checks), `story_teller.gd`
  (does it), `story_people.gd` (what creatures do). A mod with a story alone counts as one without code.
- The Inspector's side, `zeptar/story/`, is made from the same tables: a new step needs nothing there.
- `tools/zeptar_story_test.py` tests all of it in seconds, without the game. Holyland can have the same once its scripts can do as much:
  the tables and the reader know nothing of Zeptar but the item 266 a shop is paid with.

## Decided by the owner (2026-12-22)

- Verdot is its own repository, here. It is moved out of Holyland, not rewritten: source is Holyland's branch
  `feat/verdot` (same tip as `feat/verdot-bodies`), history kept.
- Holyland then uses this repository, pinned, on a new branch. PR #376 and its branch are not changed.
- **Zeptar's and Holyland's changes each go in pull requests of their own** (owner, 2026-12-23): a branch for each piece of
  work, pushed, with a PR that says what it adds, what was checked and what was not (no AI credit, no session link). Stack on
  the PR it needs. Before pushing to a PR that exists, look for PR Steward's labels. Merging is the owner's. The decomp's
  branch a PR pins is pushed too. First ones: Zeptar `feat/mods` (draft until main's conflicts are solved), Holyland
  `feat/verdot-repo` on #376. Next: Zeptar `feat/mod-items` (decomp `feat/item-room`), on `feat/mods`.
- Verdot itself: local commits, pushed when a PR pins a newer one (a PR must not name a commit GitHub lacks). No release. The owner had this repository made on GitHub (verdite-project/Verdot, private) and
  pushed once, with Zeptar's decomp branch `feat/mod-hooks`; later commits stay local until the owner asks again.
  Pushed again on 2026-12-23, before the second plan's work: this main, Zeptar's `feat/mods`, Holyland's `feat/verdot-repo`.
- Go through every stage, new maps included, without waiting between stages. Short report after each stage.
- A mod project is for one game. Holyland and Zeptar are separate kinds of project with separate code.
- Script names are separate per game: Holyland's `Holyland*` stay, Zeptar's are `Zeptar*`. No shared script API.
- Zeptar gets full mod support, equal to Holyland's or better.

## Taken as defaults

- The game is chosen when a project is first set up, then fixed, and written in `mod.json`. Each game refuses the
  other's mods. A mod.json without a game is a Holyland mod (they exist already).
- Both games use the same prebuilt libverdot (Godot 4.7.2, already in `../holyland/out/verdot/{linux,windows}`).
- A mod's save data goes inside the save file, never beside it (the owner's rule for Holyland). A save must still load
  without the mod. Exact save states load only with the same mods on.
- Mods ship only their changes, never the game's own data.
- Zeptar's area events are compiled code: mods add events in GDScript and can switch built-in ones off.

## Rules for this PC (other agents are working on it; RAM is short and swap was full)

- Before each build or game run, read `free -m`. Under 2500 MB available: do not build, do reading or editing instead.
- One heavy job at a time: never a build beside a game run or Godot. Builds use `-j6` when over 7000 MB is available, else
  `-j2`, under `systemd-run --user --scope -p MemoryMax=4000M -p MemorySwapMax=0` (2500M with `-j2`), so that this
  loop's job dies before others.
- Never rebuild Godot unless a patch to it is unavoidable; then `--jobs 2` with the same limit.
- No subagents. Stop only processes this loop started, by id.
- Games run headless, never with a window on the owner's screen.
- Work in own worktrees and branches. Never switch branches or edit in the main checkouts of `../holyland` and
  `../zeptar`, and leave other agents' worktrees alone. 89 GB of disk was free: remove own build folders when done.
- Commit messages have no session link and no AI credit.

## Stages

1. Split out: repository with history, layout with one folder per game, project kinds, tests; Holyland branch using it.
2. Zeptar mod loading: mods folder, `mod.json`, Mods page, file replacement, conflicts, changes-only packages, native
   code mods. Test mod: `../trailer-zeptar/maid-rurufon` (read only).
3. Editing existing Zeptar maps in Godot: export, view, creatures, objects, items; Play Here.
4. Stats and GDScript: events, player, creatures, items, magic; reload while playing; mod data in saves.
5. New items and creatures, models from glTF, replacing existing models.
6. New maps, with collision and visibility.

Each stage ends with tests passing, the sanitizer build run on new C/C++, a commit, and a short report.

## Progress

Work copies (this loop's own): `../verdot-wt/holyland` (branch `feat/verdot-repo`, from `feat/verdot`) and
`../verdot-wt/zeptar` (branch `feat/mods`, from `main`).

Stage 1
- [x] Repository with the plugin's 16 commits of history; files checked the same as Holyland's.
- [x] One folder a game; a new project asks for its game (`games.gd`), the other game's folder gets a `.gdignore`.
- [x] Holyland uses this repository: submodule `third_party/verdot`. Its `.gitmodules` names
      `https://github.com/verdite-project/verdot.git`, which does not exist yet: the owner has to make it and push before
      anyone else can build that branch. Proven in the game: a mod's script runs from the new place.
- [x] Holyland leaves out and refuses a mod whose `mod.json` has a "game" that is not `holyland`.

Stage 2
- [x] `port/mods/archive.hpp`, `port/include/port/disc_files.h`: archives with members replaced or added, on the disc
      itself for all that read it.
- [x] `port/mods/mod_list.hpp`, `port/include/port/mods.h`, `docs/MODS.md`: the mods folder, on and off, needs and after,
      conflicts, another game's left out, `--mods DIR|none`.
- [x] `.delta` files (`--mod-changes`), exact states only with the same mods, the Mods page (`player_menu_mods` test).
- [x] The maid as a mod: 27 of 27 pictures the same as from the patched disc; sanitizer run clean in the mods' code.
- [x] Packages: `port/mods/{zip_file,mod_package}.hpp`, a `.stmod` dropped on the game's window or put in the mods folder is
      installed at the next start; Make Mod in the dock.
- [x] Native code mods: `modding/include/zeptar_mod.h` (API 1.1), `port/plugins/`, example `modding/examples/hello`. Events, the
      scripts' functions, the save, and hooks on any function of the game.
- [x] A mod's settings (Mods page, `mods.json`) and keys (Key Bindings, `settings.ini`), for scripts and native code:
      `port/mods/mod_settings.hpp`, `port/include/port/mod_settings.h`. Tests: `mods_scripts`, `player_menu_mod_settings`,
      `controls_mods_keys`.
- [x] Windows: cross-built here and run in Wine: the scripts test with native code passes. The packages (AppImage, Windows)
      carry `verdot/`, libverdot and its C++ libraries (`packaging/mods.sh`); the packages themselves were not built.

Stage 3
- [x] `port/area_file`: an area's lists and the shared ones read and changed by field; mods' `maps/017.json` and
      `shared.json`. Seen in the game: a creature moved and one added.
- [x] `--area-export AREA|list:DIR` (area.json, area.glb), `--teleport-to`, and the Zeptar side of the plugin: open an
      area, move, add, remove and change things, save only the changes, Play Here (`tools/zeptar_editor_test.py`).
- [x] The kinds of item and object all areas share, as a scene of their own (`shared.json`).

Stage 4
- [x] Decomp branch `feat/mod-hooks` (submodule of the Zeptar worktree): the mods' hooks. It has to be pushed before
      Zeptar's branch can be built by anyone else, as does Verdot (`third_party/verdot`).
- [x] `port/include/port/scripts.h`, `port/scripts/`, `game/st_scripts.c`: Godot on a thread of its own; events, 40
      functions, `save` as the last part of the save file, reload while playing, errors and endless loops stopped.
- [x] `godot/addons/verdot/zeptar/api/`: the `Zeptar*` classes. Test: `tools/scripts_test/run.py` (`mods_scripts`).
- [x] Editor: a script for a creature, kind, object or item, and the mod's; Play Here turns mods on, reloads scripts, and
      can keep the player from being hurt.
- [x] Parts of an area's own events switched off (`events_off`); the player's magic: numbers, names, what rings give, scripts.

Stage 5
- [x] New items from the 11 blank numbers (`copy_of`), names and descriptions (`names`, `port/mods/message_table.hpp`),
      kinds of creature from other areas with model, textures, sounds and actions (`from_area`). Test: the `additions` part
      of `tools/scripts_test/run.py`; in the editor: an item's name and Starts From, Add Creature From Area.
- [x] Models of items and creatures from glTF, skeletons and blend shapes baked into poses (`zeptar/models/`, Drawn With in
      the Inspector). Seen in the game: both, the creature with its animation.
- [x] Models of objects, and room for the mods' own textures: the disc's fill the video memory in nearly every area, so the
      port has a second half only mods use (`port/mods/added_textures.hpp`; bits 0x800 of a face's page word and 0x8000 of
      its palette word, which no face on the disc has). OpenGL, Vulkan and the software renderer agree.
- [x] An item with a new model keeps the original's weapon in the hand (`held_model` for another).
- [x] Icons in the menus from one picture (`models/icon_file.gd`, Menu Picture). Seen in the Equip screen.
- [x] A mod's own weapon or shield in the hand (`held/`, `port/mods/held_weapon.hpp`, Held With): only the weapon's mesh, put
      into the game's hand when it is loaded. Not for the two-handed hand models 31 to 34. Seen: a sword, a two-handed one, a shield.

Stage 6
- [x] Zeptar: areas the disc has not (`port/include/port/areas.h`, `port/area_file/new_area.hpp`), their map from the mod, the
      rest from the player's disc or empty; plain new things without `copy_of`; creatures there; `--area-export 7:DIR` for an empty one.
- [x] Editor: New Area..., the map shown in the scene, Start, settings in the Inspector, Play Here (`zeptar/map_making/`:
      glTF to the game's map with collision, visibility and pictures). Guide: `docs/zeptar/new-areas.md`.
- [x] Seen in the game: walls, slope, pool with see-through water, borrowed creatures, a save point, a maze of 256 cells, in
      all three renderers; a script's warp, quick save and load, the automap. Visibility: 8 views in the maze the same as with
      everything visible.
- [x] A title picture, light colour, brightness and sight of its own (`title_file`, `light_percent`, `sight_percent`).
- [x] Parts shared by quarter turns (a maze of 256 cells: 4 parts). Seen and walked in the game: the same as without.
- [x] A big map is made faster: 1 s for 256 cells, 2.4 s for 484, where seeing alone took 3.7 and 20 s. What is seen from where came
      out the same as by the old way for three maps. It is still made in the editor's own thread.

Since then: settings and keys made in the dock's Mod tab; pages with choices (`game.choose`) and texts on the screen
(`show_text`) for Zeptar's scripts. Checked: full suite, sanitizer build (related tests), clang-tidy, editor test.

Also: the `Holyland*` and `Zeptar*` classes compared, which gave Zeptar's creatures orders (`walk_to`, `attack`, ...) and
`noticed`; `events_off` in the exact states' fingerprint; normals turn with their node, and mirrored nodes keep their front.

Windows, built here and run in Wine: Holyland's 87 tests and a mod with a script in the game; Zeptar's small tests of mods and
areas, and all of `tools/scripts_test/run.py`. Not tried: the packages, and real Windows.

Left over: nothing.

## Learnt

- A fresh Zeptar build needs `-DST_TEST_DISC=<cue>`, or the tests with a disc are skipped without a word.
- Shadow Tower does not update a creature over 28 m from the player, nor let it walk out of its map `region`; its own choice of
  action resets the heading. The game refills the area's light now and then: a tint is put on every frame.

- Discs: Holyland's is the path in `~/.local/share/holyland/launcher.json` (`King's Field (USA).chd` is the PS1 game);
  Zeptar's is `~/Downloads/Shadow Tower (USA)/Shadow Tower (USA)/Shadow Tower (USA).cue`.
- Godot: `~/Downloads/Godot_v4.7.2-stable_linux.x86_64`. One without a window takes over 500 MB while importing: two at a
  time at most. The kinds test takes 9 s, the Holyland editor test 16 s.
- Keep `set -o pipefail` when a test's output goes through a pipe: one killed for memory prints nothing.
- A Godot folder newly ignored leaves the project's classes with `scan_sources()`, not `scan()`.
- Do not search the whole disk with `find /`: slow.
- Shadow Tower's archives: the maid's files are members `kind * 5` (model) and `+ 1` (textures) of `CHR<area / 10>/M<area>.T`
  for (area, kind) (17, 1), (26, 1), (27, 4).
- Zeptar's full test suite takes 105 s with `ctest -j4`. A sanitizer run needs `ASAN_OPTIONS=halt_on_error=0` and
  `UBSAN_OPTIONS=halt_on_error=0:suppressions=...` (`render_pipeline.c:170` sorts nothing: an old report).
- To see the maid's place in area 17: `--start st --auto-key-test
  50:flag:14,60:warp:17:316720:260544:256900:1156 --headless --dump-frames DIR`. A creature appears only when the player is
  over 4096 units away.
- Object models are `MO.T` members type * 3, item models `ITEM.T` members model * 2 (+ 1 its textures); textures of an area
  are images one after another (its rectangle twice, then pixels; 0xFFFF ends) in `FDAT.T` 481, area * 10 and + 6.
- The game's own sources are compiled with `-Dlong=int`: no system header with integer types, no `long long`, in what they
  include (`PortScriptsInt`), and `__builtin_snprintf` for `snprintf`.
- Hitting the maid (creature 48 of area 17) starts her talk, which waits for a button: test damage on another creature.
- To build Zeptar's worktree with this repository as it is, uncommitted: `-DST_VERDOT_SOURCE=<verdot>
  -DST_VERDOT_PREBUILT=<holyland>/out/verdot`.
- A creature that is there, attacks and is not drawn has `visibility` 3. Area 17's own code sets that for places under 56
  (but type 1) until item 298 is used: look at borrowed creatures in another area.
- Areas have their own versions of creature_pick_move and the step function: hook what they all call
  (`creature_pick_weighted_script`), not their callers.
- The weapon in the hand is drawn only while swinging: test it with `--kbm-events` (`400 button down Mouse Left`).
- Which way a face looks: the disc's models have a volume below 0 (`_volume` in the editor test), glTF's above. Shields are
  mirrored. A figure of plain boxes does not show a model that is inside out: use a colour for each side.
- The game reads an area's images in runs of 32 KB and drops the row cut off at a run's end: it must be there again after it
  (`docs/AREA_FILES.md`). A title that does not end in FFFF is read again for ever: the game stays on "loading".
- A free record is all FF: `spawn_cost` 255 keeps a creature from ever coming. `Area::begin` makes a plain one.
- The areas without creatures have archives with an empty table (0 entries).
- glTF's see-through materials are `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS` in Godot. In the editor a node without an owner is not
  written to glTF. A folder called `maps` in the plugin is ignored by git and left out by the test tools.
- `/tmp` is memory (7.8 GB for everyone on the computer): delete frame dumps as soon as the picture is made.
- The computer has 16 cores: Zeptar's suite can go with more than `-j4` when memory allows.
- Zeptar for Windows on Linux: the recipe is in its `docs/BUILDING.md`; llvm-mingw is in the main Holyland checkout's
  `out/llvm-mingw-linux` (read only). A test under Wine needs `Z:` before paths it gives to scripts.
- Two games on one data folder (tests at once) had one `scripts/run`: Godot then shows an error window and waits. Each takes a
  folder of its own now (`port/scripts/own_folder.hpp`), but `mods.json` is still shared.
- Area 0's opening scene takes over a warp made before it: set flag 14 first (`--auto-key-test 50:flag:14`).
- `tools/state-compare/gen_watch.py` must be run again when a table of the game's grows.
- In `on_area_entered` a script waits a second before `game.spawn`.
- `ctest -j9` is fine for Zeptar's suite: 85 s. The sanitizer build's `player_menu_mods` fails only on the old report above.
- The Holyland editor test peaks at 2.9 GB: give it `MemoryMax=4000M` and run it alone (3000M killed it once).
