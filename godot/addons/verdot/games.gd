## The games Verdot makes mods for, and which of them this project is for. A project is for one game, chosen once: its
## scenes, scripts and mod are that game's kind, and the other games' folders are kept out of it.
@tool
extends RefCounted

const FOLDER := "res://addons/verdot"
const SETTING := "verdot/game" # (in project.godot)
## A new game is a line here and a folder with an editor.gd (game_editor.gd)
const GAMES := {
	"holyland": {"title": "Holyland", "about": "King's Field: The Ancient City (King's Field IV)"},
	"zeptar": {"title": "Zeptar", "about": "Shadow Tower"},
}


## The project's game, "" when none was chosen
static func chosen() -> String:
	var game: String = ProjectSettings.get_setting(SETTING, "")
	return game if GAMES.has(game) else ""


## Projects made before there was a choice are Holyland's: they have maps or a mod already
static func adopt_older_project() -> void:
	if chosen() != "" or not (DirAccess.dir_exists_absolute("res://my_maps") or _has_mod()):
		return
	choose("holyland")


## Makes the project one for `game`. False when project.godot cannot be written, or it has a game already.
static func choose(game: String) -> bool:
	if not GAMES.has(game) or chosen() != "":
		return false
	ProjectSettings.set_setting(SETTING, game)
	if ProjectSettings.save() != OK:
		ProjectSettings.set_setting(SETTING, null)
		return false
	return true


## Keeps the other games' folders out of the project, so that their classes are not among its own (Godot leaves a
## folder with a .gdignore alone). True when that changed what the project has: it is to be scanned again.
static func keep_out_others() -> bool:
	var changed := false
	for game: String in GAMES:
		var mark := "%s/%s/.gdignore" % [FOLDER, game]
		var out := chosen() != "" and game != chosen()
		if out == FileAccess.file_exists(mark):
			continue
		if out:
			FileAccess.open(mark, FileAccess.WRITE)
		else:
			DirAccess.remove_absolute(mark)
		changed = true
	return changed


static func editor_script(game: String) -> String:
	return "%s/%s/editor.gd" % [FOLDER, game]


static func _has_mod() -> bool:
	if not DirAccess.dir_exists_absolute("res://mods"):
		return false
	return Array(DirAccess.get_directories_at("res://mods")).any(func(name: String) -> bool:
			return FileAccess.file_exists("res://mods/%s/mod.json" % name))
