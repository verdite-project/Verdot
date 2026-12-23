## The members of the disc's archives the mod's models, icons and maps are made into, and of which file each is made:
## made_models.json in the mod says it, so that one no longer wanted is taken away, and none is made again that has not changed.
@tool
extends RefCounted

const AREAS := "files/COM/FDAT.T"
const IconFile := preload("icon_file.gd")
const MapFile := preload("../map_making/map_file.gd")
const MapPiece := preload("../map_piece.gd")
const ModelFile := preload("model_file.gd")
const ModFiles := preload("../mod_files.gd")
const NewKinds := preload("../new_kinds.gd")
const LIST := "made_models.json"
const OBJECTS := "files/COM/MO.T"
const ICONS := "files/COM/ICON.T"
const HELD := "held"
const TitleFile := preload("../map_making/title_file.gd")
const AREA_MEMBERS := 10
const MAP_FILES: Array[String] = ["blocks.bin", "drawn.bin", "walked.bin", "pictures.bin"] # as map_file.gd's contents()
const AREA_TITLE := "title.bin"
const VERSION := 5 # of what is made from the files: a new one makes them all again


## Makes what the mod's changes ask for (a record's "model_file", "held_file" and "icon_file", a new area's "map_file" and "title_file"); what is wrong or not as in the file goes in `notes`.
static func update(notes: PackedStringArray) -> void:
	var before := _read(ModFiles.folder().path_join(LIST))
	var wanted := _wanted()
	var made := {}
	for file: String in wanted:
		var source: String = wanted[file].source
		var stamp := "%d %s%s" % [VERSION, FileAccess.get_md5(source), wanted[file].get("as", "")]
		if before.get(file, "") == stamp and FileAccess.file_exists(ModFiles.folder().path_join(file)):
			made[file] = stamp
			continue
		if _make(file, wanted[file], notes):
			made[file] = stamp
	for file: String in before:
		if not made.has(file):
			for one in all_of(file):
				DirAccess.remove_absolute(ModFiles.folder().path_join(one))
			if _is_of_a_kind(file) or _is_piece(file): # (a folder of an item's own: not taken away while there is anything else in it)
				DirAccess.remove_absolute(ModFiles.folder().path_join(file.get_base_dir()))
	if made != before:
		_write(LIST, JSON.stringify(made, "  ").to_utf8_buffer())


## Every file of the mod's that was made here: none of them holds anything of the disc's
static func files() -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in _read(ModFiles.folder().path_join(LIST)):
		out.append_array(all_of(file))
	return out


## All that is made with a file: "files/COM/ITEM.T/0070.bin" -> itself and ".../0071.bin", its picture
static func all_of(file: String) -> PackedStringArray:
	if _is_of_a_kind(file) and file.ends_with(".tim"):
		return _beside(file, NewKinds.PICTURES)
	if _is_piece(file):
		return _beside(file, MAP_FILES)
	if file.begins_with(ModFiles.AREAS + "/"):
		return _beside(file, MAP_FILES) if file.get_file() == MAP_FILES[0] else PackedStringArray([file])
	if file.begins_with(HELD) or _is_of_a_kind(file):
		return [file, file.get_basename() + ".tim"]
	var after := [0, 1]
	if file.begins_with(AREAS) and int(file.get_file().get_basename()) % AREA_MEMBERS == 0:
		return [file] # (a title)
	if file.begins_with(AREAS):
		after = [0, 3, 4, 5] # (Zeptar has the lists between them)
	elif file.begins_with(OBJECTS):
		after = [0, 2] # (an object's second is its sounds)
	elif file.begins_with(ICONS):
		after = IconFile.SIZES.keys()
	return PackedStringArray(after.map(func(count: int) -> String:
			return "%s/%04d.bin" % [file.get_base_dir(), int(file.get_file().get_basename()) + count]))


static func _beside(file: String, names: Array[String]) -> PackedStringArray:
	return PackedStringArray(names.map(func(name: String) -> String: return file.get_base_dir().path_join(name)))


static func _is_piece(file: String) -> bool:
	return file.begins_with(MapPiece.FOLDER + "/")


static func _want_pieces(changes: Dictionary, out: Dictionary) -> void:
	for piece: Dictionary in changes.get("pieces", []):
		if piece.get("map_file", "") != "":
			out["%s/%s" % [piece.files, MAP_FILES[0]]] = {"source": piece.map_file, "read": MapFile.of}


# Whether it is in a folder of a new kind's own
static func _is_of_a_kind(file: String) -> bool:
	return NewKinds.FOLDERS.values().any(func(folder: String) -> bool: return file.begins_with(folder))


static func _make(file: String, wanted: Dictionary, notes: PackedStringArray) -> bool:
	var from: RefCounted = wanted.read.call(wanted.source)
	notes.append_array(from.notes)
	if from.problem != "":
		notes.append(from.problem)
		return false
	var contents: Array = from.contents()
	var into := all_of(file)
	for i in into.size():
		if not _write(into[i], contents[i]):
			notes.append("%s cannot be written." % into[i])
			return false
	return true


# How each sort of file is read: what comes of it has a `problem`, `notes` and contents(), one for each of all_of()
static func _model_of(kind: Dictionary) -> Callable:
	return func(path: String) -> RefCounted: return ModelFile.new(path, kind)


static func _title(path: String) -> RefCounted:
	return TitleFile.new(path)


static func _icon(path: String) -> RefCounted:
	return IconFile.new(path)


# The first file in the mod -> {source, read}, and "as" when more than the source says how it is made
static func _wanted() -> Dictionary:
	const ITEM_MEMBERS := 2
	const OBJECT_MEMBERS := 3
	const CREATURE_MEMBERS := 5
	var out := {}
	var all_shared := _read(ModFiles.area_file(ModFiles.SHARED))
	var new_items := NewKinds.written_out(all_shared, NewKinds.ITEMS)
	for key: String in new_items:
		var folder := NewKinds.folder_of(NewKinds.ITEMS, key)
		if new_items[key].has("model_file"):
			out[folder + "/model.bin"] = {"source": new_items[key].model_file, "read": _model_of(ModelFile.ITEM)}
		if new_items[key].has("held_file"):
			out[folder + "/held.bin"] = {"source": new_items[key].held_file, "read": _model_of(ModelFile.HELD)}
		if new_items[key].has("icon_file"):
			out[folder + "/" + NewKinds.PICTURES[0]] = {"source": new_items[key].icon_file, "read": _icon}
	var new_creatures := NewKinds.written_out(all_shared, NewKinds.CREATURES)
	for key: String in new_creatures:
		if new_creatures[key].has("model_file"):
			out[NewKinds.folder_of(NewKinds.CREATURES, key) + "/model.bin"] = {"source": new_creatures[key].model_file, "read": _model_of(ModelFile.CREATURE)}
	var new_magic := NewKinds.written_out(all_shared, NewKinds.MAGIC)
	for key: String in new_magic:
		if new_magic[key].has("model_file"):
			out[NewKinds.folder_of(NewKinds.MAGIC, key) + "/shot.bin"] = {"source": new_magic[key].model_file,
					"read": _model_of(ModelFile.shot_of(new_magic[key].copy_of)), "as": str(new_magic[key].copy_of)}
	var shared: Dictionary = all_shared.get("changed", {})
	var items: Dictionary = shared.get("item_types", {})
	var objects: Dictionary = shared.get("object_types", {})
	for type: String in objects:
		if objects[type].has("model_file"):
			out["%s/%04d.bin" % [OBJECTS, int(type) * OBJECT_MEMBERS]] = {"source": objects[type].model_file, "read": _model_of(ModelFile.OBJECT)}
	for item: String in items:
		var record: Dictionary = items[item]
		if record.has("held_file"):
			out["%s/%04d.bin" % [HELD, int(item)]] = {"source": record.held_file, "read": _model_of(ModelFile.HELD)}
		if record.has("model_file") and int(record.get("model", -1)) >= 0:
			out["files/COM/ITEM.T/%04d.bin" % (int(record.model) * ITEM_MEMBERS)] = {"source": record.model_file, "read": _model_of(ModelFile.ITEM)}
		if record.has("icon_file") and int(record.get("icon", -1)) >= 0:
			out["%s/%04d.bin" % [ICONS, int(record.icon)]] = {"source": record.icon_file, "read": _icon}
	var maps := ModFiles.folder().path_join("maps")
	for file in DirAccess.get_files_at(maps) if DirAccess.dir_exists_absolute(maps) else PackedStringArray():
		var area := int(file.get_basename())
		var changes := _read(maps.path_join(file))
		_want_pieces(changes, out)
		var map: String = changes.get("new_area", {}).get("map_file", "")
		if map != "":
			out["%s/%04d.bin" % [AREAS, area * AREA_MEMBERS + 1]] = {"source": map, "read": MapFile.of}
		var title: String = changes.get("new_area", {}).get("title_file", "")
		if title != "":
			out["%s/%04d.bin" % [AREAS, area * AREA_MEMBERS]] = {"source": title, "read": _title}
		var types: Dictionary = changes.get("changed", {}).get("creature_types", {})
		for type: String in types:
			if types[type].has("model_file"):
				out["files/CHR%d/M%02d.T/%04d.bin" % [area / 10, area, int(type) * CREATURE_MEMBERS]] = \
						{"source": types[type].model_file, "read": _model_of(ModelFile.CREATURE)}
	_want_own_areas(out)
	return out


# Those of the mod's areas with names
static func _want_own_areas(out: Dictionary) -> void:
	for key in ModFiles.own_areas():
		var changes := _read(ModFiles.area_file(key))
		var settings: Dictionary = changes.get("new_area", {})
		_want_pieces(changes, out)
		if settings.get("map_file", "") != "":
			out["%s/%s/%s" % [ModFiles.AREAS, key, MAP_FILES[0]]] = {"source": settings.map_file, "read": MapFile.of}
		if settings.get("title_file", "") != "":
			out["%s/%s/%s" % [ModFiles.AREAS, key, AREA_TITLE]] = {"source": settings.title_file, "read": _title}


static func _read(path: String) -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return read if read is Dictionary else {}


static func _write(file: String, bytes: PackedByteArray) -> bool:
	var path := ModFiles.folder().path_join(file)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := FileAccess.open(path, FileAccess.WRITE)
	return out != null and out.store_buffer(bytes)
