## The mod the project makes: one folder in res://mods, as Zeptar reads it (its docs/MODS.md)
@tool
extends RefCounted

const MODS := "res://mods"
const SHARED := -1 # (AreaData.SHARED)
const GAME := "zeptar" # (mod.json's "game": other games leave the mod out)
const DETAILS: Array[String] = ["name", "version", "author", "description"]


## The mod's folder: the only one there is, or "my-mod" until there is one
static func folder() -> String:
	for name in DirAccess.get_directories_at(MODS) if DirAccess.dir_exists_absolute(MODS) else PackedStringArray():
		if not name.begins_with("."):
			return MODS.path_join(name)
	return MODS.path_join("my-mod")


static func area_file(area: int) -> String:
	return "%s/maps/%03d.json" % [folder(), area] if area != SHARED else folder() + "/shared.json"


static func details() -> Dictionary:
	var out := {"name": "My Mod", "version": "1.0", "author": "", "description": ""}
	var file := folder() + "/mod.json"
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return out.merged(read, true) if read is Dictionary else out


## Writes mod.json, whatever else it holds kept. False when it cannot be written.
static func set_details(to: Dictionary) -> bool:
	var all := details().merged(to, true)
	all["game"] = GAME
	DirAccess.make_dir_recursive_absolute(folder())
	var file := FileAccess.open(folder() + "/mod.json", FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(all, "  ") + "\n")


static func exists() -> bool:
	return FileAccess.file_exists(folder() + "/mod.json")
