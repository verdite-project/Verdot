## One thing of an area: a creature, an object, an item, a kind of creature, or a block of the map. Where it stands is the
## node's transform; the rest of its fields are shown in the Inspector as the area's data names them, so a field Zeptar
## learns of needs nothing here.
##
## A copy of the node (Ctrl+D) is a new thing in the area, and deleting the node takes the thing out of it.
@tool
extends Node3D

const Space := preload("space.gd")
const AreaData := preload("area_data.gd")
const ADDED := -1
## What else changes with a model of the mod's: the field and what it is then (a free number for an item's)
const MODEL_FIELDS := {"item_types": "model", "creature_types": "vram_tag_count"}
const DRAWN: Array[String] = ["item_types", "object_types", "creature_types"]     # can be drawn with a glTF file
const STARTING: Array[String] = ["item_types", "object_types"] # can start as a copy of another
const COPIED: Array[String] = ["item_types", "magic"] # a copy of one of the game's is a new one of the mod's
## Shown in the Inspector, by what the mod's names call them
const TEXTS := {"items": "item_name", "descriptions": "item_description", "magic": "magic_name",
		"magic_descriptions": "magic_description", "new_creature": "creature_name"}
const FIRST_DESCRIBED := 268 # (the game shows no other items' descriptions)
const BookPage := preload("book_page.gd")
const LeadsTo := preload("leads_to.gd")
const ModFiles := preload("mod_files.gd")
const NewKinds := preload("new_kinds.gd")
const SharedKinds := preload("shared_kinds.gd")
## What each list's behaviour extends; other lists have none
const BEHAVIOURS := {"creatures": "ZeptarCreatureBehavior", "creature_types": "ZeptarCreatureBehavior",
		"objects": "ZeptarObjectBehavior", "item_types": "ZeptarItemBehavior", "magic": "ZeptarMagicBehavior"}
const KIND_FIELDS := [["items", "item"], ["creatures", "drop_items"], ["creatures", "type"]] # what holds a kind: a number, or a new one's name
const PLAYERS_MAGIC := 18 # (only the player's can have a script)

@export_storage var list := ""
@export_storage var index := ADDED   ## its number in the area's list; ADDED: not on the disc
@export_storage var copy_of := ADDED ## the number of the one it is a copy of: an added one's, or a kind's that starts from another
@export_storage var from_area := ADDED ## (a kind of creature, a block) the area copy_of is in; ADDED: this one
@export_storage var home := AreaData.SHARED ## the area `index` and `copy_of` are numbers of, where it is one put in an area
@export_storage var id := "" ## (a thing the mod adds) what the players' saves and the mod's scripts know it by
@export_storage var key := "" ## (an item, magic or kind of creature the mod adds) its name in the mod's files, "moon_blade"; "" for the disc's
@export_storage var texts := {}      ## (an item's kind) "items" or "descriptions", or (magic) "magic" or "magic_descriptions" -> what the mod calls it
@export_storage var model_file := "" ## (a kind of creature or item, or magic of the mod's own) the glTF file it is drawn with; "" the game's own model
@export_storage var held_file := "" ## (an item's kind) the glTF file it is in the player's hand; "" the game's own model
@export_storage var icon_file := "" ## (an item's kind) the picture its icon in the menus is made from; "" the game's own
@export_storage var behaviour := "" ## its script, "res://mods/<mod>/scripts/maid.gd"; "" none
@export_storage var spells := [ADDED] ## (a ring) the magics it gives, by number, or name for the mod's; [ADDED]: the disc's
@export_storage var tint := "" ## (magic of the mod's own) the one colour its pictures are shades of, "#40c0ff"; "" as the magic it starts from
@export_storage var glows := true ## (magic of the mod's own) the glow the game has around what flies
@export_storage var has_page := false ## (a kind of creature the mod adds) a page of its own in the creature book
@export_storage var page := {} ## what it says: "book" as in the mod's file
@export_storage var leads_to := {} ## (an object that is a warp) "leads_to" as in the mod's file; {}: where its params say
@export_storage var values := {}     ## field -> value as the game has it, only where it is not the disc's

var _visual: Node3D
var _walked: Node3D


func set_up(data: AreaData, in_list: String, number: int) -> void:
	list = in_list
	index = number
	home = data.number
	_place(disc_values_in(data))
	name = "%s %d" % [data.name_of(list, disc_values_in(data), number), number]


## Makes it a new thing, a copy of the disc's number `of`; ADDED: of none
func set_up_added(data: AreaData, in_list: String, of := ADDED) -> void:
	list = in_list
	index = ADDED
	copy_of = of
	home = data.number
	id = _new_id()
	_place(disc_values_in(data))
	name = "New %s" % (SharedKinds.item_name(data, of) if in_list == "item_types" else data.name_of(list, disc_values_in(data)))


## Makes it a new kind that starts as the disc's `of` (`data`: the shared kinds', or for a creature the area's that has it)
func set_up_new_kind(data: AreaData, in_list: String, called: String, of: int) -> void:
	set_up_added(data, in_list, of)
	id = ""
	key = called
	from_area = data.number if in_list == NewKinds.CREATURES else ADDED
	name = called


## Changes some of its fields, where it stands with them
func take(data: AreaData, changes: Dictionary) -> void:
	_place(changes)
	id = changes.get("id", id)
	var all := values.duplicate(true)
	for field: String in changes:
		if data.fields(list).has(field) and not AreaData.PLACED.has(field):
			all[field] = changes[field]
	values = all
	if changes.has("behaviour"):
		behaviour = ModFiles.folder().path_join(changes.behaviour)
	model_file = changes.get("model_file", model_file)
	held_file = changes.get("held_file", held_file)
	icon_file = changes.get("icon_file", icon_file)
	leads_to = changes.get("leads_to", leads_to)
	if changes.has("spells"):
		spells = changes.spells.map(_number_or_name)
	tint = changes.get("tint", tint)
	glows = changes.get("glow", glows)
	has_page = has_page or changes.has("book")
	page = changes.get("book", page)


## The record as the disc has it; an added one's original. {} when the area cannot be read.
func disc_values() -> Dictionary:
	if from_area != ADDED:
		return AreaData.of(from_area).record(list, copy_of) if AreaData.of(from_area).problem == "" else {}
	return disc_values_in(_data()) if _data() != null else {}


func disc_values_in(data: AreaData) -> Dictionary:
	if data.problem == "" and is_plain():
		return data.plain(list)
	return data.record(list, copy_of if copy_of != ADDED else index) if data.problem == "" else {}


## Whether it is a new thing that is a copy of none
func is_plain() -> bool:
	return index == ADDED and copy_of == ADDED


## Every field, changed or not
func all_values() -> Dictionary:
	return disc_values().merged(values, true)


# The disc's item its texts and spells are, where the mod gives it none
func _like() -> int:
	return copy_of if key != "" else index


## The magics a ring gives, by number, or name for the mod's
func all_spells() -> Array:
	return _data().spells(_like()) if spells == [ADDED] else spells


## What it is, by the mod's own name for it if there is one
func title() -> String:
	if list == "creatures":
		return _area().creature_title(_number_or_name(all_values().type))
	if list == "items":
		return SharedKinds.item_name(_data(), all_values().item)
	return texts.get({"magic": "magic", "creature_types": "new_creature"}.get(list, "items"), _data().name_of(list, all_values(), _like()))


# Its name in the mod's files, which scripts find it by: a kind's of the mod's own, or a thing's it adds to an area
func _has_name() -> bool:
	return key != "" or (index == ADDED and can_move() and list != "blocks")


func can_move() -> bool:
	return AreaData.PLACED_LISTS.has(list)


func set_walked_shown(shown: bool) -> void:
	if _walked != null:
		_walked.visible = shown


## Draws it again: after a value that shows was changed
func refresh() -> void:
	for old: Node3D in [_visual, _walked]:
		if old != null:
			old.queue_free()
	_visual = null
	_walked = null
	var data := _data()
	if data == null or data.problem != "" or not is_inside_tree() or _area().number == AreaData.SHARED or list == "creature_types":
		return
	set_meta("_edit_group_", true) # (a click on what is drawn picks this node)
	var now := all_values()
	if list == "blocks" and from_area != ADDED:
		data = AreaData.of(from_area)
	var mesh: Mesh = _area().creature_model(_number_or_name(now.type)) if list == "creatures" else data.model(data.model_name(list, now)) \
			if list == "blocks" else SharedKinds.mesh(data, list, now)
	if mesh != null:
		_visual = _mesh_node(mesh)
	elif can_move():
		_visual = _marker()
	if list != "blocks":
		return
	if data.model("walked_%d" % now.part) != null:
		_walked = _mesh_node(data.model("walked_%d" % now.part))
		_walked.visible = _area().show_walked


## (a block) How far along a ray, in this node's space, what is walked on is first met; INF when it is not
func distance_along(from: Vector3, direction: Vector3) -> float:
	var data := AreaData.of(from_area) if from_area != ADDED else _data()
	var ground: TriangleMesh = data.ground_of(int(all_values().part)) if data != null and data.problem == "" else null
	var hit := ground.intersect_ray(from, direction) if ground != null else {}
	return from.distance_to(hit.position) if not hit.is_empty() else INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and list == "blocks":
		Space.keep_on_cells(self, Basis.from_euler(Space.block_turn_to_godot(Space.block_turn_to_game(basis))))


func _enter_tree() -> void:
	set_notify_transform(list == "blocks")
	_come_from_another_area()
	_tell_copies_apart()
	refresh.call_deferred()


# Pasted from another area's scene: its numbers are that area's
func _come_from_another_area() -> void:
	var area := _area()
	if area == null or not can_move() or home < 0 or area.number == home or area.number < 0 or AreaData.of(home).problem != "":
		return
	if list == "blocks":
		if from_area == ADDED:
			copy_of = index if index != ADDED else copy_of
			from_area = home
	else:
		var all: Dictionary = AreaData.of(home).record(list, copy_of if copy_of != ADDED else index).merged(values, true)
		for field: String in AreaData.PLACED:
			all.erase(field)
		if list == "creatures" and not all.type is String:
			all.type = load("res://addons/verdot/zeptar/area_changes.gd").add_creature_kind(home, int(all.type)) # (it preloads this file)
		values = all
		copy_of = ADDED
	index = ADDED
	home = area.number
	id = _new_id()


# A duplicated node has its original's number. The one that comes later among the nodes is the copy.
func _tell_copies_apart() -> void:
	if (COPIED.has(list) or key != "") and _area() != null:
		_name_the_copy()
	if _area() == null or not can_move():
		return
	if index == ADDED:
		if id != "" and _area().records().any(func(other: Node3D) -> bool: return other != self and other.id == id):
			id = _new_id()
		return
	for other in _area().records():
		if other != self and other.list == list and other.index == index:
			copy_of = index
			index = ADDED
			id = _new_id()
			return


# Never one that was used before: a save may still say that one is dead
static func _new_id() -> String:
	return "%08x" % randi()


# A copy of an item's or a magic's node is a new one that starts from the same
func _name_the_copy() -> void:
	var others: Array = _area().records().filter(func(other: Node3D) -> bool: return other != self and other.list == list)
	var is_copy := others.any(func(other: Node3D) -> bool: return other.key == key if key != "" else other.key == "" and other.index == index)
	if not is_copy:
		return
	var called := title()
	if key == "":
		copy_of = index if copy_of == ADDED else copy_of
		if list == NewKinds.MAGIC and not _data().named("magic").has(copy_of):
			copy_of = _data().named("magic")[0] # (the game has no other that the player could cast)
		index = ADDED
	key = NewKinds.key_for(called, others.map(func(other: Node3D) -> String: return other.key))
	for field: String in ["model", "icon"]: # (those are the game's own numbers: a new item's files are found by its name)
		if (model_file if field == "model" else icon_file) != "":
			_set_number(field, ADDED)


func _place(from: Dictionary) -> void:
	if from.has("position"):
		position = Space.position_to_godot(from.position)
	if from.has("facing"):
		rotation = Space.facing_to_godot(from.facing)
	if from.has("rotation"):
		basis = Space.rotation_to_godot(from.rotation)
	if from.has("turn"):
		rotation = Space.block_turn_to_godot(int(from.turn))


func _area() -> Node:
	var node := get_parent()
	while node != null and not node.has_method("area_data"):
		node = node.get_parent()
	return node


# (a new kind of creature is as an area has it: the shared kinds' data know none)
func _data() -> AreaData:
	if key != "" and list == NewKinds.CREATURES:
		return AreaData.of(from_area)
	return _area().area_data() if _area() != null else null


# ---- What is drawn (nodes of ours alone: not in the scene's file, nor in its tree) -----------------------------------

func _mesh_node(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node, false, INTERNAL_MODE_BACK)
	return node


# A box with its name, for what the game draws nothing for
func _marker() -> Node3D:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.4, 0.6, 1.0)
	body.mesh = box
	body.material_override = material
	body.position.y = 0.2
	var label := Label3D.new()
	label.text = title()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.position.y = 0.45
	label.visibility_range_end = 25.0
	body.add_child(label)
	add_child(body, false, INTERNAL_MODE_BACK)
	return body


# ---- The Inspector ---------------------------------------------------------------------------------------------------

func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var data := _data()
	if data == null or data.problem != "" or list == "":
		return out
	out.append({"name": "what", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY})
	if _has_name():
		out.append({"name": "name_in_files", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR})
	if _can_have_script():
		out.append({"name": "script_file", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FILE_PATH,
				"hint_string": "*.gd"})
	if _can_be_drawn():
		out.append({"name": "drawn_with", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FILE_PATH,
				"hint_string": "*.glb,*.gltf"})
	if list == "item_types":
		out.append({"name": "held_with", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FILE_PATH,
				"hint_string": "*.glb,*.gltf"})
		out.append({"name": "menu_picture", "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FILE_PATH,
				"hint_string": "*.png,*.webp,*.jpg"})
	if list == "item_types" and data.is_ring(_like()):
		out.append({"name": "gives_magic", "type": TYPE_INT, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FLAGS,
				"hint_string": ",".join(data.named("magic").map(func(magic: int) -> String:
						return "%s:%d" % [SharedKinds.magic_name(data, magic), 1 << magic]))})
	if list == "item_types" and data.is_ring(_like()) and not _own_magic().is_empty():
		out.append({"name": "gives_new_magic", "type": TYPE_ARRAY, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_TYPE_STRING,
				"hint_string": "%d/%d:%s" % [TYPE_INT, PROPERTY_HINT_ENUM, ",".join(_own_magic().map(func(called: String) -> String:
						return _new_choice(_own_magic_title(called), called)))]})
	if list == NewKinds.MAGIC and key != "":
		out.append({"name": "with_glow", "type": TYPE_BOOL, "usage": PROPERTY_USAGE_EDITOR})
		out.append({"name": "one_colour", "type": TYPE_BOOL, "usage": PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_UPDATE_ALL_IF_MODIFIED})
		if tint != "":
			out.append({"name": "colour", "type": TYPE_COLOR, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_COLOR_NO_ALPHA})
	for text in _texts():
		out.append({"name": TEXTS[text], "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR,
				"hint": PROPERTY_HINT_MULTILINE_TEXT if text.ends_with("descriptions") else PROPERTY_HINT_NONE})
	if _can_start_from_another():
		out.append({"name": "starts_from", "type": TYPE_INT, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_ENUM,
				"hint_string": "%s%s" % ["Itself:%d," % ADDED if key == "" else "", ",".join(_kinds_to_start_from(data).map(func(number: int) -> String:
						return _choice(data.name_of(list, {}, number), number)))]})
	if _can_have_page():
		out.append_array(BookPage.properties(has_page))
	if _is_warp():
		out.append_array(LeadsTo.properties(leads_to))
	for field: String in data.fields(list):
		if not AreaData.PLACED.has(field):
			out.append(_property(data, field))
	return out


# (the disc's own magic keeps its models: a new one that starts from it can have others)
func _can_be_drawn() -> bool:
	return DRAWN.has(list) or (list == NewKinds.MAGIC and key != "")


func _can_start_from_another() -> bool:
	return STARTING.has(list) or (list == NewKinds.MAGIC and key != "")


func _kinds_to_start_from(data: AreaData) -> Array:
	return data.named("items") if list == NewKinds.ITEMS else data.named("magic") if list == "magic" else range(data.count(list))


# The names of the new magics here (in the scene: also those not saved yet), and what players call one
func _own_magic() -> Array:
	return _area().records().filter(func(other: Node3D) -> bool: return other.list == NewKinds.MAGIC and other.key != "").map(
			func(other: Node3D) -> String: return other.key)


func _own_magic_title(called: String) -> String:
	return _area().records().filter(func(other: Node3D) -> bool: return other.list == NewKinds.MAGIC and other.key == called)[0].title()


# Which of TEXTS it has
func _texts() -> Array:
	if list == "magic":
		return ["magic", "magic_descriptions"] if key != "" else ["magic"] if _data().named("magic").has(index) else []
	if list == NewKinds.CREATURES and key != "":
		return ["new_creature"]
	if list != "item_types":
		return []
	return ["items", "descriptions"] if key != "" or index >= FIRST_DESCRIBED else ["items"]


func _disc_text(text: String) -> String:
	return "" if text.ends_with("descriptions") else _data().name_of(list, disc_values(), _like())


func _can_have_script() -> bool:
	return BEHAVIOURS.has(list) and (list != "magic" or index < PLAYERS_MAGIC)


func _can_have_page() -> bool:
	return list == NewKinds.CREATURES and key != ""


func _is_warp() -> bool:
	return list == "objects" and int(_data().record("object_types", int(all_values().type)).get("kind", 0)) in LeadsTo.WARPS


# The magics a ring gives, a bit each
static func _bits(magics: Array) -> int:
	return magics.reduce(func(bits: int, magic: Variant) -> int: return bits if magic is String else bits | 1 << magic, 0)


static func _choice(title_of: String, number: int) -> String:
	return "%s (%d):%d" % [title_of.replace(",", " ").replace(":", " "), number, number]


# (its name in the files tells two of one title apart)
static func _new_choice(title_of: String, called: String) -> String:
	return "%s (%s):%d" % [title_of.replace(",", " ").replace(":", " "), called, NewKinds.to_choice(called)]


func _property(data: AreaData, field: String) -> Dictionary:
	const LIMITS := {"u8": "0,255", "s8": "-128,127", "u16": "0,65535", "s16": "-32768,32767", "u32": "0,4294967295", "u4": "0,15"}
	var choices := _choices(data, field)
	var kind: Dictionary = data.fields(list)[field]
	var out := {"name": field, "type": TYPE_INT, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_RANGE, "hint_string": LIMITS[kind.type]}
	if choices != "":
		out.hint = PROPERTY_HINT_ENUM
		out.hint_string = choices
	if kind.count > 1:
		out.type = TYPE_ARRAY
		out.hint_string = "%d/%d:%s" % [TYPE_INT, out.hint, out.hint_string]
		out.hint = PROPERTY_HINT_TYPE_STRING
	return out


# "" for a field that is only a number
func _choices(data: AreaData, field: String) -> String:
	var numbers := []
	var name_it := func(item: Variant) -> String: return SharedKinds.item_name(data, item)
	match [list, field]:
		["items", "item"]:
			numbers = SharedKinds.named_items(data)
		["creatures", "drop_items"]:
			numbers = [AreaData.NOTHING] + SharedKinds.named_items(data)
		["creatures", "type"]:
			numbers = _area().creature_kinds()
			name_it = _area().creature_title
		["creature_types", "kind"]:
			numbers = [AreaData.NOTHING] + data.named("creatures")
			name_it = data.creature_name
		_:
			return ""
	for now: Variant in _as_array(all_values()[field]):
		if not numbers.has(now if now is String else int(now)):
			numbers.append(now if now is String else int(now)) # (what the disc has here, whatever it is)
	return ",".join(numbers.map(func(number: Variant) -> String:
			return _new_choice(name_it.call(number), number) if number is String else _choice(name_it.call(number), number)))


func _get(property: StringName) -> Variant:
	var data := _data()
	if data == null or data.problem != "" or list == "":
		return null
	if property == &"what":
		var number := "new" if is_plain() else "new, a copy of %d" % copy_of if index == ADDED else "number %d" % index
		return "%s (%s)" % [title(), number]
	if property == &"name_in_files" and _has_name():
		return key if key != "" else id
	if property == &"script_file" and _can_have_script():
		return behaviour
	if property == &"drawn_with" and _can_be_drawn():
		return model_file
	if property == &"menu_picture" and list == "item_types":
		return icon_file
	if property == &"held_with" and list == "item_types":
		return held_file
	if property == &"starts_from" and _can_start_from_another():
		return copy_of
	if property == &"gives_magic" and data.is_ring(_like()):
		return _bits(all_spells())
	if property == &"gives_new_magic" and data.is_ring(_like()):
		return all_spells().filter(func(magic: Variant) -> bool: return magic is String).map(NewKinds.to_choice)
	if property == &"with_glow" and list == NewKinds.MAGIC:
		return glows
	if property == &"one_colour" and list == NewKinds.MAGIC:
		return tint != ""
	if property == &"colour" and list == NewKinds.MAGIC:
		return Color.from_string(tint, Color.WHITE)
	if BookPage.is_one(property) and _can_have_page():
		return has_page if property == BookPage.HAS else BookPage.shown(page, property)
	if property in LeadsTo.ALL and _is_warp():
		return LeadsTo.shown(leads_to, property)
	var text: Variant = TEXTS.find_key(String(property))
	if text != null and _texts().has(text):
		return texts.get(text, _disc_text(text))
	return _whole(all_values()[String(property)]) if _is_shown(property) else null


func _set(property: StringName, value: Variant) -> bool:
	if property == &"name_in_files" and _has_name():
		var field := "key" if key != "" else "id"
		var taken: bool = _area() != null and _area().records().any(func(other: Node3D) -> bool: return other != self and other.get(field) == value)
		if NewKinds.is_key(value) and not taken:
			set(field, value)
		return true
	if property == &"script_file" and _can_have_script():
		behaviour = value
		return true
	if property == &"drawn_with" and _can_be_drawn():
		_draw_with(value)
		return true
	if property == &"menu_picture" and list == "item_types":
		_show_in_menus(value)
		return true
	if property == &"held_with" and list == "item_types":
		held_file = value
		return true
	if property == &"gives_magic" and list == "item_types" and _data() != null:
		var magics := range(PLAYERS_MAGIC).filter(func(magic: int) -> bool: return int(value) & 1 << magic)
		_give_magic(magics + all_spells().filter(func(magic: Variant) -> bool: return magic is String))
		return true
	if property == &"gives_new_magic" and list == "item_types" and _data() != null:
		_give_magic(all_spells().filter(func(magic: Variant) -> bool: return not magic is String) + _names_chosen(value))
		return true
	if property == &"with_glow" and list == NewKinds.MAGIC:
		glows = value
		return true
	if property == &"one_colour" and list == NewKinds.MAGIC:
		tint = "" if not value else tint if tint != "" else "#ffffff"
		notify_property_list_changed()
		return true
	if property == &"colour" and list == NewKinds.MAGIC:
		tint = "#" + (value as Color).to_html(false)
		return true
	if BookPage.is_one(property) and _can_have_page():
		if property == BookPage.HAS:
			has_page = value
			notify_property_list_changed()
		else:
			page = BookPage.changed(page, property, value)
		return true
	if property in LeadsTo.ALL and _data() != null and _is_warp():
		leads_to = LeadsTo.changed(leads_to, property, value)
		notify_property_list_changed()
		return true
	if property == &"starts_from" and _can_start_from_another():
		copy_of = value
		values = {} # (what was changed was of the one before)
		_draw_with(model_file)
		_show_in_menus(icon_file)
		notify_property_list_changed()
		return true
	var text: Variant = TEXTS.find_key(String(property))
	if text != null and _texts().has(text) and _data() != null:
		texts = texts.duplicate()
		if value == "" or value == _disc_text(text) and key == "":
			texts.erase(text)
		else:
			texts[text] = value
		return true
	if not _is_shown(property):
		return false
	var disc: Variant = _whole(disc_values()[String(property)])
	if disc is Array:
		value = Array(value).map(func(number: Variant) -> int: return 0 if number == null else int(number))
		value.resize(disc.size()) # (there are as many as the game has)
		value = value.map(func(number: Variant) -> int: return 0 if number == null else number)
	if [list, String(property)] in KIND_FIELDS:
		value = _kinds_chosen(value)
	var all := values.duplicate(true)
	if typeof(value) == typeof(disc) and value == disc:
		all.erase(String(property))
	else:
		all[String(property)] = value
	values = all
	if is_inside_tree():
		refresh()
	return true


func _give_magic(magics: Array) -> void:
	spells = [ADDED] if magics == _data().spells(_like()) else magics


# (a place just added in the Inspector has nothing chosen yet: the first the ring does not give)
func _names_chosen(choices: Array) -> Array:
	var out := []
	var others := _own_magic()
	for choice: Variant in choices:
		var chosen: Variant = NewKinds.from_choice(choice, others + all_spells().filter(func(magic: Variant) -> bool: return magic is String)) \
				if choice is int and choice != 0 else null
		if not chosen is String:
			var left := others.filter(func(one: String) -> bool: return not out.has(one) and not choices.has(NewKinds.to_choice(one)))
			chosen = left[0] if not left.is_empty() else null
		if chosen is String and not out.has(chosen):
			out.append(chosen)
	return out


# An item's own model needs a number no other has; a creature's textures are one column of the game's video memory
func _draw_with(file: String) -> void:
	model_file = file
	if not MODEL_FIELDS.has(list) or key != "":
		return
	var field: String = MODEL_FIELDS[list]
	_set_number(field, ADDED if file == "" else 1 if list == "creature_types" else _area().free_item_number(self, field))
	_area().draw_again()


func _show_in_menus(file: String) -> void:
	icon_file = file
	if key != "":
		return
	_set_number("icon", ADDED if file == "" else _area().free_item_number(self, "icon"))


# ADDED: the disc's own
func _set_number(field: String, number: int) -> void:
	var all := values.duplicate(true)
	all.erase(field)
	if number != ADDED and number != int(disc_values()[field]):
		all[field] = number
	values = all


func _property_can_revert(property: StringName) -> bool:
	return _is_shown(property) or property in [&"script_file", &"drawn_with", &"held_with", &"menu_picture", &"starts_from", &"item_name", &"item_description", &"magic_name", &"creature_name", &"gives_magic", &"magic_description", &"gives_new_magic"]


func _property_get_revert(property: StringName) -> Variant:
	if property in [&"script_file", &"drawn_with", &"held_with", &"menu_picture"]:
		return ""
	if property == &"starts_from":
		return ADDED
	if property in [&"item_name", &"magic_name", &"creature_name"]:
		return _disc_text(TEXTS.find_key(String(property)))
	if property == &"gives_magic":
		return _bits(_data().spells(_like()))
	if property == &"gives_new_magic":
		return []
	if property in [&"item_description", &"magic_description"]:
		return ""
	return _whole(disc_values()[String(property)]) if _is_shown(property) else null


func _is_shown(property: StringName) -> bool:
	var data := _data()
	return data != null and data.problem == "" and list != "" and data.fields(list).has(String(property)) \
			and not AreaData.PLACED.has(String(property))


static func _number_or_name(value: Variant) -> Variant:
	return value if value is String else int(value)


static func _as_array(value: Variant) -> Array:
	return value if value is Array else [value]


# (JSON's numbers are read as floats)
static func _whole(value: Variant) -> Variant:
	return value.map(func(number: Variant) -> int: return NewKinds.to_choice(number)) if value is Array else NewKinds.to_choice(value)


# Back from the Inspector's numbers
static func _kinds_chosen(value: Variant) -> Variant:
	var names := SharedKinds.new_items().keys() + SharedKinds.new_creatures().keys()
	return value.map(func(choice: int) -> Variant: return NewKinds.from_choice(choice, names)) if value is Array \
			else NewKinds.from_choice(value, names)
