# Verdot

Makes mods for the Verdite Project's games in [Godot](https://godotengine.org) 4.7: maps, items, creatures, and scripts
in GDScript.

| Project for | Game | Mod file |
| --- | --- | --- |
| [Holyland](https://github.com/verdite-project/holyland) | King's Field: The Ancient City | `.hlmod` |
| [Zeptar](https://github.com/verdite-project/zeptar) | Shadow Tower | `.stmod` |

You need the game's port and your own disc image. Nothing from the disc is in this repository, or in the mods you make.

Open `godot/` in Godot. A new project asks which game it is for. That cannot be changed later: make another project for
another game.

- [New areas for Shadow Tower](docs/zeptar/new-areas.md)
- [Changing the game's maps](docs/zeptar/maps.md)
- [Stories for Shadow Tower](docs/zeptar/stories.md)

## What is where

- `godot/addons/verdot/`: the plugin. `games.gd` lists the games, `game_editor.gd` is what each game's part gives the
  plugin, and each game's part is a folder of its own that shares nothing with the others.
- `runtime/`: what Godot is built from as a library, to run mods' scripts in the games. `tools/build_runtime.py` builds it.
- `tests/`, `tools/*_test.py`: tests, run in Godot without a window.

## Tests

```sh
tools/project_kinds_test.py --godot GODOT
tools/zeptar_story_test.py --godot GODOT
tools/holyland_editor_test.py --godot GODOT --kf4 KF4 --disc "King's Field IV.iso"
```
