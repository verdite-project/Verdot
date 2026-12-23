## The kinds of item and object as the mod has them (its shared.json), for the areas they are in: an area's own data
## knows only the disc's.
@tool
extends RefCounted

const AreaData := preload("area_data.gd")
const ModFiles := preload("mod_files.gd")
const NewKinds := preload("new_kinds.gd")

static var _read := {}
static var _read_at := -1 # when the file read was written


## `item`: a number, or the name of a new one
static func item_name(data: AreaData, item: Variant) -> String:
	if item is String:
		return new_items().get(item, {}).get("name", item)
	item = int(item)
	return _changes().get("names", {}).get("items", {}).get(str(item), data.item_name(item))


static func magic_name(data: AreaData, magic: int) -> String:
	return _changes().get("names", {}).get("magic", {}).get(str(magic), data.magic_name(magic))


## The mod's new items: name -> record (NewKinds.written_out)
static func new_items() -> Dictionary:
	return NewKinds.written_out(_changes(), NewKinds.ITEMS)


## The mod's new kinds of creature, as well: of each, "from_area" and "copy_of" say whose copy it is
static func new_creatures() -> Dictionary:
	return NewKinds.written_out(_changes(), NewKinds.CREATURES)


## The name of a new kind of creature
static func creature_name(key: String) -> String:
	var kind: Dictionary = new_creatures().get(key, {})
	if kind.is_empty() or kind.has("name") or AreaData.of(int(kind.from_area)).problem != "":
		return kind.get("name", key)
	var source: AreaData = AreaData.of(int(kind.from_area))
	return source.creature_name(int(kind.kind)) if kind.has("kind") else source.creature_type_name(int(kind.copy_of))


## What it is drawn with; null when it has no model
static func creature_model(key: String) -> Mesh:
	var kind: Dictionary = new_creatures().get(key, {})
	if kind.has("model_file"):
		return AreaData.model_in(kind.model_file)
	if kind.is_empty() or AreaData.of(int(kind.from_area)).problem != "":
		return null
	return AreaData.of(int(kind.from_area)).model("creature_%d" % int(kind.copy_of))


## Every number the disc or the mod has a name for, and the names of the mod's new items
static func named_items(data: AreaData) -> Array:
	var out := data.named("items")
	for item: String in _changes().get("names", {}).get("items", {}):
		if not out.has(int(item)):
			out.append(int(item))
	return out + new_items().keys()


## The kinds of object that are drawn with a model of the mod's
static func own_objects() -> Array:
	var kinds: Dictionary = _changes().get("changed", {}).get("object_types", {})
	return kinds.keys().filter(func(kind: String) -> bool: return kinds[kind].has("model_file")).map(
			func(kind: String) -> int: return int(kind))


## What an item or an object is drawn with; null when it has no model
static func mesh(data: AreaData, list: String, values: Dictionary) -> Mesh:
	var kinds := "item_types" if list == "items" else "object_types"
	var what: Variant = values.item if list == "items" else values.type
	var kind: Dictionary = new_items().get(what, {}) if what is String else _changes().get("changed", {}).get(kinds, {}).get(str(int(what)), {})
	var number := int(what) if not what is String else int(kind.get("copy_of", 0))
	if kind.has("model_file"):
		return AreaData.model_in(kind.model_file)
	var like := {"item": kind.get("copy_of", number), "type": number}
	return data.model(data.model_name(list, like))


static func _changes() -> Dictionary:
	var path := ModFiles.area_file(ModFiles.SHARED)
	var now := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	if now != _read_at:
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if now != 0 else null
		_read = read if read is Dictionary else {}
		_read_at = now
	return _read
