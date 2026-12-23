## The mod the project makes: one folder in res://mods, as Zeptar reads it (its docs/MODS.md)
@tool
extends RefCounted

const MODS := "res://mods"
const SHARED := -1 # (AreaData.SHARED)
const AREAS := "areas" # (its folder with a folder for each area of the mod's own)
const GAME := "zeptar" # (mod.json's "game": other games leave the mod out)
const DETAILS: Array[String] = ["name", "version", "author", "description"]


## The mod's folder: the only one there is, or "my-mod" until there is one
static func folder() -> String:
	for name in DirAccess.get_directories_at(MODS) if DirAccess.dir_exists_absolute(MODS) else PackedStringArray():
		if not name.begins_with("."):
			return MODS.path_join(name)
	return MODS.path_join("my-mod")


## The file of changes to an area: one of the game's by number, one of the mod's own by name
static func area_file(area: Variant) -> String:
	if area is String:
		return area_folder(area) + "/area.json"
	return "%s/maps/%03d.json" % [folder(), area] if area != SHARED else folder() + "/shared.json"


## Where an area of the mod's own is, with all that is made for it
static func area_folder(key: String) -> String:
	return "%s/%s/%s" % [folder(), AREAS, key]


## The names of the areas of the mod's own
static func own_areas() -> PackedStringArray:
	var all := folder().path_join(AREAS)
	return DirAccess.get_directories_at(all) if DirAccess.dir_exists_absolute(all) else PackedStringArray()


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


## Zips the mod's folder as a .stmod. What went wrong, "" when nothing did.
static func make_package(to: String) -> String:
	var files := _files_in(folder())
	if files.is_empty() or Array(files) == ["mod.json"]:
		return "There is nothing in the mod yet: change an area and save it, or write a script."
	var zip := ZIPPacker.new()
	var error := zip.open(to)
	for file in files:
		if error != OK:
			break
		error = zip.start_file(folder().get_file().path_join(file))
		if error == OK:
			error = zip.write_file(FileAccess.get_file_as_bytes(folder().path_join(file)))
		if error == OK:
			error = zip.close_file()
	if error == OK:
		error = zip.close()
	return "" if error == OK else "%s cannot be written: %s" % [to, error_string(error)]


## Whole members of the disc's archives, which may hold the game's own data (Zeptar's docs/MODS.md: share a .delta)
static func whole_members() -> PackedStringArray:
	return PackedStringArray(Array(_files_in(folder())).filter(func(file: String) -> bool:
			return file.begins_with("files/") and file.get_extension() == "bin"))


static func _files_in(at: String, inside := "") -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(at.path_join(inside)):
		if not file.begins_with(".") and file.get_extension() not in ["uid", "import"]:
			out.append(inside.path_join(file))
	for name in DirAccess.get_directories_at(at.path_join(inside)):
		if not name.begins_with("."):
			out.append_array(_files_in(at, inside.path_join(name)))
	return out


static func exists() -> bool:
	return FileAccess.file_exists(folder() + "/mod.json")
