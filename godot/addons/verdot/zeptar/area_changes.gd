## The mod's side of an area: <mod>/maps/NNN.json (the shared kinds': <mod>/shared.json), only what differs from the disc's (its format: Zeptar's docs/MODS.md).
## Made from a scene, and a scene made from it.
@tool
extends RefCounted

const Area := preload("area.gd")
const ModFiles := preload("mod_files.gd")
const AreaData := preload("area_data.gd")
const NewItems := preload("new_items.gd")
const Record := preload("record.gd")
const Space := preload("space.gd")
const NEAR := 0.0006 # metres: more than a scene's file loses, less than a unit of the game's


## The scene of an area with a mod's changes ({}: as on the disc). Null when the area's files cannot be read.
static func scene_of(area: int, changes: Dictionary) -> Area:
	var root := Area.new()
	root.number = area
	var data := root.area_data()
	if data.problem != "":
		root.free()
		return null
	root.name = "Area %03d" % area if area != AreaData.SHARED else "Items and Objects"
	if changes.has("new_area"):
		root.take_own(changes)
	for part: String in changes.get("events_off", []):
		root.events_off |= 1 << Area.EVENTS.find(part) if Area.EVENTS.has(part) else 0
	for list: String in data.edited_lists():
		var folder := Node3D.new()
		folder.name = Area.FOLDERS[list]
		folder.set_meta("_edit_lock_", true)
		root.add_child(folder)
		folder.owner = root
		_add_records(data, changes, list, folder)
	return root


## What to save of a scene; {} when it is the disc's area unchanged. Adds to `notes` what could not be kept.
static func of_scene(root: Area, notes: PackedStringArray) -> Dictionary:
	var data := root.area_data()
	var changed := {}
	var added := {}
	var seen := {}
	var names := {}
	var new_items := {}
	for record in root.records():
		var difference := difference_of(root, record)
		if difference.has("behaviour") and difference.behaviour.begins_with("res://"):
			notes.append("%s: its script is not in the mod's folder, %s, so it is left out." % [record.name, ModFiles.folder()])
			difference.erase("behaviour")
		if record.key != "":
			new_items[record.key] = _new_item(record, difference)
			continue
		if record.index == Record.ADDED:
			if record.is_plain():
				difference.merge(_whole_of(root, record))
			else:
				difference["copy_of"] = record.copy_of
			added.get_or_add(record.list, []).append(difference)
			continue
		seen[[record.list, record.index]] = true
		if record.copy_of != Record.ADDED:
			difference["copy_of"] = record.copy_of
		if record.from_area != Record.ADDED:
			difference["from_area"] = record.from_area
		difference.merge(_files_and_spells(record))
		for text: String in record.texts:
			names.get_or_add(text, {})[str(record.index)] = record.texts[text]
		if not difference.is_empty():
			changed.get_or_add(record.list, {})[str(record.index)] = difference
	var out := {"format": 1}
	if not new_items.is_empty():
		out["new"] = {NewItems.LIST: new_items}
	if root.number != AreaData.SHARED:
		out["area"] = root.number
	var empty := 1 if root.number == AreaData.SHARED else 2 # (the format, and the area's number)
	var off := Area.EVENTS.filter(func(part: String) -> bool: return root.events_off & 1 << Area.EVENTS.find(part))
	if not off.is_empty():
		out["events_off"] = off
	if root.own:
		out["new_area"] = root.own_settings()
		if root.title != "":
			names["areas"] = {str(root.number): root.title}
	for part: Array in [["changed", changed], ["removed", _removed(data, seen, notes)], ["added", added], ["names", names]]:
		if not part[1].is_empty():
			out[part[0]] = part[1]
	for list: String in added:
		var most: int = data.room(list) - data.used(list) + out.get("removed", {}).get(list, []).filter(
				func(index: int) -> bool: return index < data.room(list)).size()
		if added[list].size() > most:
			notes.append("%s: the game has room for %d new ones here; the last %d will be left out." % [
					Area.FOLDERS[list], most, added[list].size() - most])
	return out if out.size() > empty else {}


static func _files_and_spells(record: Record) -> Dictionary:
	var out := {}
	for file: String in ["model_file", "held_file", "icon_file"]:
		if record.get(file) != "":
			out[file] = record.get(file)
	if record.spells != [Record.ADDED]:
		out["spells"] = record.spells
	return out


# An item the mod adds: all of it is in its own record
static func _new_item(record: Record, difference: Dictionary) -> Dictionary:
	var out := {"copy_of": record.copy_of}
	for text: String in ["items", "descriptions"]:
		if record.texts.has(text):
			out["name" if text == "items" else "description"] = record.texts[text]
	return out.merged(difference).merged(_files_and_spells(record))


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var changes: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return changes if changes is Dictionary else {}


## With what in the mod's file no scene shows (written by hand), so that saving keeps it: names, and new items that are
## copies of another mod's
static func with_the_rest(changes: Dictionary, before: Dictionary) -> Dictionary:
	var items := NewItems.outside(before)
	if not items.is_empty():
		changes = {"format": 1}.merged(changes, true)
		changes["new"] = {NewItems.LIST: changes.get("new", {}).get(NewItems.LIST, {}).merged(items)}
	var others := {}
	for kind: String in before.get("names", {}):
		if not Record.TEXTS.has(kind):
			others[kind] = before.names[kind]
	if others.is_empty():
		return changes
	var out := {"format": 1}.merged(changes, true)
	out["names"] = others.merged(changes.get("names", {}), true)
	return out


## The areas the mod adds to the game's: [{area, title}]
static func own_areas() -> Array:
	var out := []
	var folder := ModFiles.folder().path_join("maps")
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var changes := read(folder.path_join(file))
		if changes.has("new_area"):
			var number := int(file.get_basename())
			out.append({"area": number, "title": changes.get("names", {}).get("areas", {}).get(str(number), "")})
	return out


## The areas its kinds of creature come from
static func areas_used(changes: Dictionary) -> Array:
	var out := []
	for record: Dictionary in changes.get("changed", {}).get("creature_types", {}).values():
		if record.has("from_area") and not out.has(int(record.from_area)):
			out.append(int(record.from_area))
	return out


## An unchanged area has no file. False when it cannot be written.
static func write(path: String, changes: Dictionary) -> bool:
	if changes.is_empty():
		return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(_whole(changes), "  ") + "\n")


## The fields of a record that are not the disc's (an added one's: not its original's)
static func difference_of(root: Node3D, record: Record) -> Dictionary:
	var out := record.values.duplicate(true)
	if record.behaviour != "":
		out["behaviour"] = record.behaviour.trim_prefix(ModFiles.folder() + "/")
	if not record.can_move():
		return out
	var disc := record.disc_values()
	var place := place_in(root, record)
	if (place.origin - Space.position_to_godot(disc.position)).abs()[
			(place.origin - Space.position_to_godot(disc.position)).abs().max_axis_index()] > NEAR:
		out["position"] = Space.position_to_game(place.origin)
	if disc.has("facing") and Space.facing_to_game(place.basis) != posmod(int(disc.facing), Space.TURN):
		out["facing"] = Space.facing_to_game(place.basis)
	if disc.has("rotation") and not _same_turn(place.basis.orthonormalized(), Space.rotation_to_godot(disc.rotation)):
		out["rotation"] = Space.rotation_to_game(place.basis)
	return out


# What Zeptar must know of a thing that is a copy of none, though it be 0
static func _whole_of(root: Node3D, record: Record) -> Dictionary:
	var out := {"position": Space.position_to_game(place_in(root, record).origin)}
	for field: String in ["type", "item"]:
		if record.all_values().has(field):
			out[field] = record.all_values()[field]
	return out


## Where it is in the area, through whatever it was put under
static func place_in(root: Node3D, node: Node3D) -> Transform3D:
	var place := node.transform
	var parent := node.get_parent()
	while parent != null and parent != root:
		if parent is Node3D:
			place = parent.transform * place
		parent = parent.get_parent()
	return place


static func _same_turn(a: Basis, b: Basis) -> bool:
	const HALF_A_UNIT := TAU / Space.TURN / 2
	return a.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()) < HALF_A_UNIT


static func _add_records(data: AreaData, changes: Dictionary, list: String, folder: Node3D) -> void:
	var removed: Array = changes.get("removed", {}).get(list, [])
	var changed: Dictionary = changes.get("changed", {}).get(list, {})
	for index in data.count(list):
		if not data.has(list, index) or removed.has(float(index)):
			continue
		var record := Record.new()
		record.set_up(data, list, index)
		var given: Dictionary = changed.get(str(index), {})
		record.copy_of = int(given.get("copy_of", Record.ADDED))
		record.from_area = int(given.get("from_area", Record.ADDED))
		if ["item_types", "magic"].has(list):
			for text: String in Record.TEXTS:
				if (text == "magic") == (list == "magic") and changes.get("names", {}).get(text, {}).has(str(index)):
					record.texts[text] = changes.names[text][str(index)]
		record.take(data, given)
		_put(record, folder)
	if list == NewItems.LIST:
		var new_items := NewItems.written_out(changes)
		for key: String in new_items:
			var record := Record.new()
			record.set_up_new_item(data, key, new_items[key].copy_of)
			if new_items[key].has("name"):
				record.texts["items"] = new_items[key].name
			if new_items[key].has("description"):
				record.texts["descriptions"] = new_items[key].description
			record.take(data, new_items[key])
			_put(record, folder)
	for addition: Dictionary in changes.get("added", {}).get(list, []):
		if not addition.has("copy_of") or data.has(list, int(addition.copy_of)):
			var record := Record.new()
			record.set_up_added(data, list, int(addition.get("copy_of", Record.ADDED)))
			record.take(data, addition)
			_put(record, folder)


static func _put(record: Record, folder: Node3D) -> void:
	if not record.can_move():
		record.set_meta("_edit_lock_", true)
	folder.add_child(record, true)
	record.owner = folder.owner


static func _removed(data: AreaData, seen: Dictionary, notes: PackedStringArray) -> Dictionary:
	var out := {}
	for list: String in data.edited_lists():
		var gone := range(data.count(list)).filter(func(index: int) -> bool:
				return data.has(list, index) and not seen.has([list, index]))
		if gone.is_empty():
			continue
		if AreaData.PLACED_LISTS.has(list):
			out[list] = gone
		else:
			notes.append("%s cannot be taken out: they stay as they are on the disc." % Area.FOLDERS[list])
	return out


# JSON.stringify writes 5.0 for what the game's files have as 5; every number of theirs is whole
static func _whole(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = _whole(value[key])
		return out
	if value is Array:
		return value.map(_whole)
	return int(value) if value is float else value
