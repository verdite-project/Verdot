## The kinds of item and object as the mod has them (its shared.json), for the areas they are in: an area's own data
## knows only the disc's.
@tool
extends RefCounted

const AreaData := preload("area_data.gd")
const ModFiles := preload("mod_files.gd")

static var _read := {}
static var _read_at := -1 # when the file read was written


static func item_name(data: AreaData, item: int) -> String:
	return _changes().get("names", {}).get("items", {}).get(str(item), data.item_name(item))


static func magic_name(data: AreaData, magic: int) -> String:
	return _changes().get("names", {}).get("magic", {}).get(str(magic), data.magic_name(magic))


## Every number the disc or the mod has a name for
static func named_items(data: AreaData) -> Array:
	var out := data.named("items")
	for item: String in _changes().get("names", {}).get("items", {}):
		if not out.has(int(item)):
			out.append(int(item))
	return out


## The kinds of object that are drawn with a model of the mod's
static func own_objects() -> Array:
	var kinds: Dictionary = _changes().get("changed", {}).get("object_types", {})
	return kinds.keys().filter(func(kind: String) -> bool: return kinds[kind].has("model_file")).map(
			func(kind: String) -> int: return int(kind))


## What an item or an object is drawn with; null when it has no model
static func mesh(data: AreaData, list: String, values: Dictionary) -> Mesh:
	var kinds := "item_types" if list == "items" else "object_types"
	var number := int(values.item if list == "items" else values.type)
	var kind: Dictionary = _changes().get("changed", {}).get(kinds, {}).get(str(number), {})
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
