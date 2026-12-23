## Makes the scripts of a mod's behaviours: <mod>/scripts/*.gd, with the functions the game calls to choose from
@tool
extends RefCounted

const Area := preload("area.gd")
const ModFiles := preload("mod_files.gd")
const Record := preload("record.gd")

# What a new script starts with, by the class it extends (api/ has all there is and what each does)
const STARTS := {
	"ZeptarModBehavior": "func on_area_entered(area: int) -> void:\n\tgame.notice(\"Welcome to %s\" % game.area_name(area))\n",
	"ZeptarItemBehavior": "# A carried item's; on_hit is a weapon's, on_player_hurt a worn one's\nfunc on_use(_use: ZeptarUse) -> void:\n\tpass\n",
	"ZeptarMagicBehavior": "func on_cast(_cast: ZeptarCast) -> void:\n\tpass\n\n\nfunc on_hit(_hit: ZeptarHit) -> void:\n\tpass\n",
	"ZeptarCreatureBehavior": "func on_spawn() -> void:\n\tpass\n\n\nfunc on_hurt(_hit: ZeptarHit) -> void:\n\tpass\n\n\nfunc on_death() -> void:\n\tpass\n",
	"ZeptarObjectBehavior": "func on_use() -> void:\n\tpass\n",
}


## The path of the whole mod's script, made when it has none; "" when it cannot be
static func make_main() -> String:
	var now: String = ModFiles.details().get("script", "")
	if now != "" and FileAccess.file_exists(ModFiles.folder().path_join(now)):
		return ModFiles.folder().path_join(now)
	var path := _write("main", "ZeptarModBehavior")
	if path == "" or not ModFiles.set_details({"script": path.trim_prefix(ModFiles.folder() + "/")}):
		return ""
	return path


## The path of a script for a record that can have one, which the caller gives it; "" when it cannot be made
static func make_for(record: Record, area: Area) -> String:
	var data := area.area_data()
	return _write(record.key if record.key != "" else data.name_of(record.list, record.all_values(), record.index), Record.BEHAVIOURS[record.list])


static func _write(title: String, extending: String) -> String:
	var folder := ModFiles.folder() + "/scripts"
	var file_name := _plain(title)
	var path := "%s/%s.gd" % [folder, file_name]
	var number := 2
	while FileAccess.file_exists(path):
		path = "%s/%s_%d.gd" % [folder, file_name, number]
		number += 1
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(path, FileAccess.WRITE)
	var written := file != null and file.store_string("extends %s\n\n\n%s" % [extending, STARTS[extending]])
	return path if written else ""


# "SHORT SWORD" -> "short_sword"
static func _plain(title: String) -> String:
	var out := ""
	for letter in title.to_lower():
		out += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	out = "_".join(out.split("_", false))
	return out if out != "" else "script"
