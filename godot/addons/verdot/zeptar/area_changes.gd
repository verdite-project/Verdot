## The mod's side of an area: <mod>/maps/NNN.json, <mod>/areas/<name>/area.json for one of its own (the shared kinds': <mod>/shared.json), only what differs from the disc's (its format: Zeptar's docs/MODS.md).
## Made from a scene, and a scene made from it.
@tool
extends RefCounted

const Area := preload("area.gd")
const ModFiles := preload("mod_files.gd")
const AreaData := preload("area_data.gd")
const NewKinds := preload("new_kinds.gd")
const Record := preload("record.gd")
const Space := preload("space.gd")
const NEAR := 0.0006 # metres: more than a scene's file loses, less than a unit of the game's


## The scene of an area with a mod's changes ({}: as on the disc). Null when the area's files cannot be read.
static func scene_of(id: Variant, changes: Dictionary) -> Area:
	var root := Area.new()
	var area: int = id if id is int else AreaData.NEW
	root.number = area
	root.key = id if id is String else ""
	var data := root.area_data()
	if data.problem != "":
		root.free()
		return null
	root.name = "Items and Kinds" if area == AreaData.SHARED else root.key.capitalize() if root.key != "" else "Area %03d" % area
	if changes.has("new_area"):
		root.take_own(changes)
	root.take_pieces(changes.get("pieces", []))
	root.take_lighting(changes.get("lighting", {}))
	for part: String in changes.get("events_off", []):
		root.events_off |= 1 << Area.EVENTS.find(part) if Area.EVENTS.has(part) else 0
	if area == AreaData.SHARED:
		root.kinds_known = kinds_in(changes)
	for list: String in data.edited_lists():
		var folder := Node3D.new()
		folder.name = Area.FOLDERS[list if area != AreaData.SHARED or list != NewKinds.CREATURES else "new_creatures"]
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
	var new := {}
	for record in root.records():
		var difference := difference_of(root, record)
		if difference.has("behaviour") and difference.behaviour.begins_with("res://"):
			notes.append("%s: its script is not in the mod's folder, %s, so it is left out." % [record.name, ModFiles.folder()])
			difference.erase("behaviour")
		if record.key != "":
			new.get_or_add(record.list, {})[record.key] = _new_kind(record, difference)
			continue
		if record.index == Record.ADDED:
			if record.is_plain():
				difference.merge(_whole_of(root, record))
			else:
				difference["copy_of"] = record.copy_of
				if record.from_area != Record.ADDED:
					difference["from_area"] = record.from_area
			if record.id != "" and record.list != "blocks":
				difference["id"] = record.id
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
	if not new.is_empty():
		out["new"] = new
	if root.number != AreaData.SHARED and root.key == "":
		out["area"] = root.number
	var empty := out.size() if new.is_empty() else 0 # (the format, and the area's number)
	var off := Area.EVENTS.filter(func(part: String) -> bool: return root.events_off & 1 << Area.EVENTS.find(part))
	if not off.is_empty():
		out["events_off"] = off
	if root.own:
		out["new_area"] = root.own_settings()
		if root.title != "" and root.key == "":
			names["areas"] = {str(root.number): root.title}
	for part: Array in [["pieces", root.pieces().map(func(piece: Node3D) -> Dictionary: return piece.to_json(place_in(root, piece).origin))], ["lighting", root.lighting() if root.number != AreaData.SHARED else {}], ["changed", changed], ["removed", _removed(data, seen, notes)], ["added", added], ["names", names]]:
		if not part[1].is_empty():
			out[part[0]] = part[1]
	for list: String in added:
		var most: int = data.room_for_new(list, out.get("removed", {}).get(list, []))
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
	if record.tint != "":
		out["tint"] = record.tint
	if not record.glows:
		out["glow"] = false
	if record.has_page:
		out["book"] = record.page
	return out


# A kind the mod adds: all of it is in its own record
static func _new_kind(record: Record, difference: Dictionary) -> Dictionary:
	var out := {"copy_of": record.copy_of}
	if record.from_area != Record.ADDED:
		out["from_area"] = record.from_area
	for text: String in record.texts:
		out["description" if text.ends_with("descriptions") else "name"] = record.texts[text]
	return out.merged(difference).merged(_files_and_spells(record))


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var changes: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return changes if changes is Dictionary else {}


## The names of the new kinds in a file of changes
static func kinds_in(changes: Dictionary) -> Array:
	return NewKinds.FOLDERS.keys().reduce(func(all: Array, list: String) -> Array: return all + changes.get("new", {}).get(list, {}).keys(), [])


## With what in the mod's file the scene does not show, so that saving keeps it: names written by hand, new kinds that are
## copies of another mod's, and those that came into the file since the scene knew it (`known`: Area.kinds_known)
static func with_the_rest(changes: Dictionary, before: Dictionary, known: Array) -> Dictionary:
	for list: String in NewKinds.FOLDERS:
		var kinds := NewKinds.outside(before, list)
		var in_file: Dictionary = before.get("new", {}).get(list, {})
		for key: String in in_file:
			if not known.has(key):
				kinds[key] = in_file[key]
		if not kinds.is_empty():
			changes = {"format": 1}.merged(changes, true)
			changes["new"] = changes.get("new", {}).duplicate()
			changes.new[list] = changes.new.get(list, {}).merged(kinds)
	var others := {}
	for kind: String in before.get("names", {}):
		if not Record.TEXTS.has(kind):
			others[kind] = before.names[kind]
	if others.is_empty():
		return changes
	var out := {"format": 1}.merged(changes, true)
	out["names"] = others.merged(changes.get("names", {}), true)
	return out


## The areas the mod adds to the game's: [{area, title}], `area` a name, or a number for one made before they had names
static func own_areas() -> Array:
	var out := []
	var folder := ModFiles.folder().path_join("maps")
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var changes := read(folder.path_join(file))
		if changes.has("new_area"):
			var number := int(file.get_basename())
			out.append({"area": number, "title": changes.get("names", {}).get("areas", {}).get(str(number), "")})
	for key in ModFiles.own_areas():
		var changes := read(ModFiles.area_file(key))
		if changes.has("new_area"):
			out.append({"area": key, "title": changes.new_area.get("name", key.replace("_", " "))})
	return out


## Gives the mod a kind of creature that starts as number `type` of the area `from`: its name. One that is there already, and
## as the disc has it, is taken again. "" when the file cannot be written.
static func add_creature_kind(from: int, type: int) -> String:
	var file := ModFiles.area_file(ModFiles.SHARED)
	var changes := {"format": 1}.merged(read(file), true)
	var kinds: Dictionary = changes.get_or_add("new", {}).get_or_add(NewKinds.CREATURES, {})
	var plain := {"copy_of": type, "from_area": from}
	for key: String in kinds:
		if kinds[key].size() == plain.size() and int(kinds[key].get("copy_of", -1)) == type and int(kinds[key].get("from_area", -1)) == from:
			return key
	var key := NewKinds.key_for(AreaData.of(from).creature_type_name(type), kinds_in(changes))
	kinds[key] = plain
	return key if write(file, changes) else ""


## The areas its kinds of creature come from, and the mod's new ones, which any area may have
static func areas_used(changes: Dictionary) -> Array:
	var out := []
	for kind: Dictionary in NewKinds.written_out(read(ModFiles.area_file(ModFiles.SHARED)), NewKinds.CREATURES).values():
		if not out.has(int(kind.from_area)):
			out.append(int(kind.from_area))
	for record: Dictionary in changes.get("changed", {}).get("creature_types", {}).values() + changes.get("added", {}).get("blocks", []):
		if record.has("from_area") and not out.has(int(record.from_area)):
			out.append(int(record.from_area))
	return out


## An unchanged area has no file. False when it cannot be written.
static func write(path: String, changes: Dictionary) -> bool:
	if changes.is_empty():
		return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK
	return write_as_it_is(path, _whole(changes))


## The same with its fractions, for what is not in the game's units
static func write_as_it_is(path: String, what: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(_shortest(what), "  ") + "\n")


## The fields of a record that are not the disc's (an added one's: not its original's)
static func difference_of(root: Node3D, record: Record) -> Dictionary:
	var out := record.values.duplicate(true)
	if record.behaviour != "":
		out["behaviour"] = record.behaviour.trim_prefix(ModFiles.folder() + "/")
	if not record.leads_to.is_empty():
		out["leads_to"] = record.leads_to
	if not record.can_move():
		return out
	var disc := record.disc_values()
	var place := place_in(root, record)
	if (place.origin - Space.position_to_godot(disc.position)).abs()[
			(place.origin - Space.position_to_godot(disc.position)).abs().max_axis_index()] > NEAR:
		out["position"] = Space.position_to_game(place.origin)
	if disc.has("facing") and Space.facing_to_game(place.basis) != posmod(int(disc.facing), Space.TURN):
		out["facing"] = Space.facing_to_game(place.basis)
	if disc.has("turn") and Space.block_turn_to_game(place.basis) != int(disc.turn) & 3:
		out["turn"] = Space.block_turn_to_game(place.basis)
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
	for index in data.count(list) if data.has_list(list) else 0:
		if not data.has(list, index) or removed.has(float(index)):
			continue
		var record := Record.new()
		record.set_up(data, list, index)
		var given: Dictionary = changed.get(str(index), {})
		record.copy_of = int(given.get("copy_of", Record.ADDED))
		record.from_area = int(given.get("from_area", Record.ADDED))
		if ["item_types", "magic"].has(list):
			for text: String in Record.TEXTS:
				if text.begins_with("magic") == (list == "magic") and changes.get("names", {}).get(text, {}).has(str(index)):
					record.texts[text] = changes.names[text][str(index)]
		record.take(data, given)
		_put(record, folder)
	if data.number == AreaData.SHARED and NewKinds.FOLDERS.has(list):
		var kinds := NewKinds.written_out(changes, list)
		for key: String in kinds:
			var source: AreaData = AreaData.of(int(kinds[key].from_area)) if list == NewKinds.CREATURES else data
			var record := Record.new()
			record.set_up_new_kind(source, list, key, kinds[key].copy_of)
			if kinds[key].has("name"):
				record.texts[{NewKinds.ITEMS: "items", NewKinds.CREATURES: "new_creature", NewKinds.MAGIC: "magic"}[list]] = kinds[key].name
			if kinds[key].has("description"):
				record.texts["magic_descriptions" if list == NewKinds.MAGIC else "descriptions"] = kinds[key].description
			record.take(source, kinds[key])
			_put(record, folder)
	for addition: Dictionary in changes.get("added", {}).get(list, []):
		var source: AreaData = AreaData.of(int(addition.from_area)) if addition.has("from_area") else data
		if not addition.has("copy_of") or source.has(list, int(addition.copy_of)):
			var record := Record.new()
			record.from_area = int(addition.get("from_area", Record.ADDED))
			record.set_up_added(source, list, int(addition.get("copy_of", Record.ADDED)))
			record.home = data.number
			record.id = "" # (what an older file says nothing of is known by its place in it)
			record.take(data, addition)
			_put(record, folder)


static func _put(record: Record, folder: Node3D) -> void:
	if not record.can_move() or record.list == "blocks": # (the map stays where it is until Edit Map is on)
		record.set_meta("_edit_lock_", true)
	folder.add_child(record, true)
	record.owner = folder.owner


static func _removed(data: AreaData, seen: Dictionary, notes: PackedStringArray) -> Dictionary:
	var out := {}
	for list: String in data.edited_lists().filter(data.has_list):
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
	return _with_numbers(value, func(number: float) -> int: return int(number))


static func _shortest(value: Variant) -> Variant:
	return _with_numbers(value, func(number: float) -> Variant: return int(number) if number == floorf(number) else number)


static func _with_numbers(value: Variant, written: Callable) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = _with_numbers(value[key], written)
		return out
	if value is Array:
		return value.map(_with_numbers.bind(written))
	return written.call(value) if value is float else value
