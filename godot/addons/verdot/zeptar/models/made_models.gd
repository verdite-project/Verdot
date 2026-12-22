## The members of the disc's archives the mod's models are made into, and what is made of which glTF file: made_models.json
## in the mod says it, so that one no longer wanted is taken away, and none is made again that has not changed.
@tool
extends RefCounted

const ModelFile := preload("model_file.gd")
const ModFiles := preload("../mod_files.gd")
const LIST := "made_models.json"
const VERSION := 1 # of what model_file.gd makes: a new one makes them all again


## Makes what the mod's changes ask for (a record's "model_file"); what is wrong or not as in the file goes in `notes`.
static func update(notes: PackedStringArray) -> void:
	var before := _read(ModFiles.folder().path_join(LIST))
	var wanted := _wanted()
	var made := {}
	for file: String in wanted:
		var source: String = wanted[file].source
		var stamp := "%d %s" % [VERSION, FileAccess.get_md5(source)]
		if before.get(file, "") == stamp and FileAccess.file_exists(ModFiles.folder().path_join(file)):
			made[file] = stamp
			continue
		var model := ModelFile.new(source, wanted[file].kind)
		notes.append_array(model.notes)
		if model.problem != "":
			notes.append(model.problem)
		elif not _write(file, model.model) or not _write(textures_of(file), model.textures):
			notes.append("%s cannot be written." % file)
		else:
			made[file] = stamp
	for file: String in before:
		if not made.has(file):
			DirAccess.remove_absolute(ModFiles.folder().path_join(file))
			DirAccess.remove_absolute(ModFiles.folder().path_join(textures_of(file)))
	if made != before:
		_write(LIST, JSON.stringify(made, "  ").to_utf8_buffer())


## Every file of the mod's that was made here: none of them holds anything of the disc's
static func files() -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in _read(ModFiles.folder().path_join(LIST)):
		out.append_array([file, textures_of(file)])
	return out


## The member after it: "files/COM/ITEM.T/0070.bin" -> ".../0071.bin"
static func textures_of(file: String) -> String:
	return "%s/%04d.bin" % [file.get_base_dir(), int(file.get_file().get_basename()) + 1]


# The model's file in the mod -> {source, kind}
static func _wanted() -> Dictionary:
	const ITEM_MEMBERS := 2
	const CREATURE_MEMBERS := 5
	var out := {}
	var items: Dictionary = _read(ModFiles.area_file(ModFiles.SHARED)).get("changed", {}).get("item_types", {})
	for record: Dictionary in items.values():
		if record.has("model_file") and int(record.get("model", -1)) >= 0:
			out["files/COM/ITEM.T/%04d.bin" % (int(record.model) * ITEM_MEMBERS)] = {"source": record.model_file, "kind": ModelFile.ITEM}
	var maps := ModFiles.folder().path_join("maps")
	for file in DirAccess.get_files_at(maps) if DirAccess.dir_exists_absolute(maps) else PackedStringArray():
		var area := int(file.get_basename())
		var types: Dictionary = _read(maps.path_join(file)).get("changed", {}).get("creature_types", {})
		for type: String in types:
			if types[type].has("model_file"):
				out["files/CHR%d/M%02d.T/%04d.bin" % [area / 10, area, int(type) * CREATURE_MEMBERS]] = \
						{"source": types[type].model_file, "kind": ModelFile.CREATURE}
	return out


static func _read(path: String) -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return read if read is Dictionary else {}


static func _write(file: String, bytes: PackedByteArray) -> bool:
	var path := ModFiles.folder().path_join(file)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := FileAccess.open(path, FileAccess.WRITE)
	return out != null and out.store_buffer(bytes)
