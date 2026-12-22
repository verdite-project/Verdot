# Verdot build loop

Working state of the loop that builds Verdot. Read this first each round; update "Progress" before ending one.

**Ends 2026-12-22 at 22:00 local time.** Check `date` at the start of each round and before any long step. Start nothing
after about 21:30 that cannot be finished, tested and committed by 22:00. At the end: commit what works, write down what
is unfinished, stop the loop, report.

## Decided by the owner (2026-12-22)

- Verdot is its own repository, here. It is moved out of Holyland, not rewritten: source is Holyland's branch
  `feat/verdot` (same tip as `feat/verdot-bodies`), history kept.
- Holyland then uses this repository, pinned, on a new branch. PR #376 and its branch are not changed.
- Local commits only. No push, no GitHub repository, no PR, no release.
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
- [ ] Holyland uses this repository: submodule `third_party/verdot`; delete its `editor/godot`, `verdot/`,
      `tools/verdot_build.py`, `tools/map_editor_test.py`, `tests/map_editor`. To change with it: `CMakeLists.txt` (about
      lines 930-960), `packaging/payload.sh`, `tools/release_local.sh`, `.github/workflows/release.yml`,
      `port/verdot/verdot.cpp:45` and `port/include/port/verdot.h` (scripts are now in
      `res://addons/verdot/holyland/api`), `tests/verdot_project_test.cpp`. The library's `BUILT_FROM` stamp changes with
      the moved inputs: do not rebuild Godot for that.
- [ ] Holyland refuses a mod whose `mod.json` has a "game" that is not `holyland`.

Stage 2
- [x] `port/mods/archive.hpp`: an archive with members replaced or added (unit test, ASan + UBSan).
- [ ] The rebuilt archives on the disc: after its last sector (207528), found by `port_disc_find`, read by
      `port_disc_read_raw` (`port/platform/disc.c`; all of the game's and the menus' reads go through the two).
- [ ] `port/mods/mods.hpp`: `mods/<id>/mod.json`, `files/CHR1/M17.T/0005.bin`; on and off; overlaps; needs and after.
- [ ] Changes-only files; save states only with the same mods; Mods page; native code mods.

## Learnt

- Discs: Holyland's is the path in `~/.local/share/holyland/launcher.json` (`King's Field (USA).chd` is the PS1 game);
  Zeptar's is `~/Downloads/Shadow Tower (USA)/Shadow Tower (USA)/Shadow Tower (USA).cue`.
- Godot: `~/Downloads/Godot_v4.7.2-stable_linux.x86_64`. One without a window takes over 500 MB while importing: two at a
  time at most. The kinds test takes 9 s, the Holyland editor test 16 s.
- Keep `set -o pipefail` when a test's output goes through a pipe: one killed for memory prints nothing.
- A Godot folder newly ignored leaves the project's classes with `scan_sources()`, not `scan()`.
- Do not search the whole disk with `find /`: slow.
- Shadow Tower's archives: the maid's files are members `kind * 5` (model) and `+ 1` (textures) of `CHR<area / 10>/M<area>.T`
  for (area, kind) (17, 1), (26, 1), (27, 4).
