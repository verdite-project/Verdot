## An area of Shadow Tower in the editor, or (AreaData.SHARED) the kinds of item and object all areas share: the scene's root. Its things (record.gd) are nodes under it, a folder node for
## each list; the models are drawn from the files made from the player's disc and are not in the scene.
@tool
extends Node3D

const AreaData := preload("area_data.gd")
const LightPlace := preload("light_place.gd")
const LightShare := preload("light_share.gd")
const MapFile := preload("map_making/map_file.gd")
const MapPiece := preload("map_piece.gd")
const Record := preload("record.gd")
const SharedKinds := preload("shared_kinds.gd")
const Space := preload("space.gd")
const LOCKED := "_edit_lock_" # (the editor's)
const START := "Start" # the node where the player comes in, looking as a camera does
const FOLDERS := {"creatures": "Creatures", "objects": "Objects", "items": "Items", "creature_types": "Creature Types", "blocks": "Blocks",
		"item_types": "Items", "new_creatures": "Creatures", "object_types": "Object Kinds", "magic": "Magic"}

@export_storage var number := AreaData.SHARED
@export_storage var key := "" ## the name in the mod of an area of its own (its number is then AreaData.NEW), "" for one with a number
@export_storage var kinds_known := [] ## (the shared kinds) names of the mod's new ones its file had when it was opened or saved
@export_storage var own := false ## whether the mod adds it to the game's areas; if not, it is the disc's

## Parts of the area's own code that do not run: Zeptar's docs/MODS.md, "An area's own events" (bits, as EVENTS has them)
@export_flags("Arrival", "Every Frame", "Examining", "Picking Up and Using Items", "Special Objects", "Player's Death", "Creatures' Rules")
var events_off := 0

@export_group("Area of the Mod's")
@export var title := "" ## Its name on the map and in the menus: capitals, digits, spaces, ' ( )
@export_file("*.glb", "*.gltf") var map_file := "": ## The glTF file its map is made from
	set(file):
		map_file = file
		_show_map()
@export_enum("Tower:tower", "Cave:cave", "Fire:fire") var light := "tower"
@export_file("*.png", "*.jpg", "*.webp") var title_file := "" ## Shown over the area as the player comes in: square, on black
@export var sounds := 17 ## The disc's area whose sounds it has
@export var music := 17  ## The disc's area whose music it has

@export_group("Light")
@export_color_no_alpha var light_colour := Color.WHITE ## What the light is multiplied by: white leaves it as it is
@export_range(0.0, 4.0, 0.05) var brightness := 1.0 ## How bright the light is; 1 is as the disc has it
@export_range(0.25, 4.0, 0.05) var sight := 1.0 ## How far one sees before the dark; 1 is as the disc has it

const EVENTS: Array[String] = ["arrival", "frame", "examine", "items", "objects", "death", "creatures"]

var show_walked := false:
	set(shown):
		show_walked = shown
		for record in records():
			record.set_walked_shown(shown)
		_show_map()

var _map: Node3D # what is drawn of the map of an area of the mod's


## What it is known by: its name in the mod, or its number
func id() -> Variant:
	return key if key != "" else number


## What the area is on the disc. Its `problem` says when it could not be read.
func area_data() -> AreaData:
	return AreaData.of(number)


## Its map, null when it is one of the disc's or has no file yet
func own_map() -> MapFile:
	return MapFile.of(map_file) if own and FileAccess.file_exists(map_file) else null


## How far along a ray (Godot's space) what is walked on is first met; INF when it is not
func distance_along(from: Vector3, direction: Vector3) -> float:
	var nearest := INF
	for part: Node3D in records().filter(func(record: Record) -> bool: return record.list == "blocks") + pieces():
		var place := part.global_transform.affine_inverse()
		nearest = minf(nearest, part.distance_along(place * from, place.basis * direction))
	if own_map() != null and own_map().ground != null:
		var hit := own_map().ground.intersect_ray(from, direction)
		nearest = minf(nearest, from.distance_to(hit.position) if not hit.is_empty() else INF)
	return nearest


## The maps of the mod's put in it
func pieces() -> Array:
	return find_children("*", "Node3D").filter(func(node: Node) -> bool: return node is MapPiece)


func take_pieces(given: Array) -> void:
	for one: Dictionary in given:
		var piece := MapPiece.new()
		piece.name = String(one.get("files", "Piece")).get_file().capitalize()
		piece.take(one)
		add_child(piece, true)
		piece.owner = self


## "new_area" of the mod's file (Zeptar's docs/MODS.md), and back
func own_settings() -> Dictionary:
	var out := {"map_file": map_file, "light": light, "sounds": sounds, "music": music}
	out.merge(_light())
	if key != "" and title != "":
		out["name"] = title
	if title_file != "":
		out["title_file"] = title_file
	var start := get_node_or_null(START) as Node3D
	if start != null:
		out["start"] = {"position": Space.position_to_game(start.position), "heading": Space.heading_to_game(start.basis)}
	return out


func take_own(changes: Dictionary) -> void:
	var settings: Dictionary = changes.new_area
	own = true
	title = settings.get("name", "") if key != "" else changes.get("names", {}).get("areas", {}).get(str(number), "")
	light = settings.get("light", light)
	_take_light(settings)
	title_file = settings.get("title_file", "")
	sounds = int(settings.get("sounds", sounds))
	music = int(settings.get("music", music))
	map_file = settings.get("map_file", "")
	if settings.has("start"):
		var start := Marker3D.new()
		start.name = START
		start.gizmo_extents = Space.EYES
		start.position = Space.position_to_godot(settings.start.position)
		start.rotation = Space.heading_to_godot(settings.start.heading)
		add_child(start)
		start.owner = self


## "lighting" of the mod's file: the light of one of the disc's areas, and the places in any with a light of their own
func lighting() -> Dictionary:
	var out := {} if own else _light()
	var places := light_places().map(func(place: LightPlace) -> Dictionary: return place.to_json(global_transform.affine_inverse() * place.global_position if is_inside_tree() else place.position))
	if not places.is_empty():
		out["places"] = places
	return out


func take_lighting(given: Dictionary) -> void:
	if given.has("light_percent") or given.has("sight_percent"):
		_take_light(given)
	for one: Dictionary in given.get("places", []):
		var place := LightPlace.new()
		place.name = "Light"
		place.take(one)
		add_child(place, true)
		place.owner = self


func light_places() -> Array:
	return find_children("*", "Node3D").filter(func(node: Node) -> bool: return node is LightPlace)


# What is not as the game has it
func _light() -> Dictionary:
	var out := {}
	if LightShare.percent(light_colour, brightness) != LightShare.AS_IT_IS:
		out["light_percent"] = LightShare.percent(light_colour, brightness)
	if roundi(sight * 100) != 100:
		out["sight_percent"] = roundi(sight * 100)
	return out


func _take_light(given: Dictionary) -> void:
	var shown := LightShare.shown(given.get("light_percent", LightShare.AS_IT_IS))
	light_colour = shown[0]
	brightness = shown[1]
	sight = given.get("sight_percent", 100) / 100.0


## Every record's node, wherever in the scene it was put
func records() -> Array[Record]:
	var out: Array[Record] = []
	_gather(self, out)
	return out


## Whether the blocks of its map can be picked in the view
func is_map_edited() -> bool:
	return records().any(func(record: Record) -> bool: return record.list == "blocks" and not record.has_meta(LOCKED))


func let_map_be_edited(on: bool) -> void:
	for record in records():
		if record.list == "blocks" and on:
			record.remove_meta(LOCKED)
		elif record.list == "blocks":
			record.set_meta(LOCKED, true)


## The kinds of creature things here can be: the area's own by number, and the mod's new ones by name
func creature_kinds() -> Array:
	return range(area_data().count("creature_types")).filter(func(type: int) -> bool: return creature_model(type) != null) \
			+ SharedKinds.new_creatures().keys()


func creature_title(type: Variant) -> String:
	if type is String:
		return SharedKinds.creature_name(type)
	var source := _source_of(type)
	return source[0].creature_type_name(source[1])


## null when the area has no such kind: the number is free
func creature_model(type: Variant) -> Mesh:
	if type is String:
		return SharedKinds.creature_model(type)
	var own := kind(type)
	if own != null and own.model_file != "":
		return area_data().model_in(own.model_file)
	var source := _source_of(type)
	return source[0].model("creature_%d" % source[1])


## Draws the things here again: a kind's model has changed
func draw_again() -> void:
	for record in records():
		if record.is_inside_tree():
			record.refresh()


## A number for the "model" or "icon" of the mod's that the item `of` has: one no item of the disc's or the mod's uses; -1
## when there is none
func free_item_number(of: Record, field: String) -> int:
	const PLACES := {"model": 127, "icon": 200} # (the game has a place for so many)
	var taken := {}
	for item in area_data().count("item_types"):
		taken[int(area_data().record("item_types", item).get(field, -1))] = true
	for record in records():
		if record != of and record.list == "item_types":
			taken[int(record.all_values()[field])] = true
	for number: int in PLACES[field]:
		if not taken.has(number):
			return number
	return -1


## The record of a kind of creature
func kind(type: int) -> Record:
	for record in records():
		if record.list == "creature_types" and record.index == type:
			return record
	return null


# [AreaData, number]: where a kind of creature's model and name are
func _source_of(type: int) -> Array:
	var record := kind(type)
	if record == null or record.copy_of == Record.ADDED:
		return [area_data(), type]
	return [AreaData.of(record.from_area) if record.from_area != Record.ADDED else area_data(), record.copy_of]


## Where a list's new records go
func folder(list: String) -> Node:
	if number == AreaData.SHARED and list == "creature_types":
		list = "new_creatures"
	var found := get_node_or_null(NodePath(FOLDERS[list]))
	return found if found != null else self


func _gather(node: Node, out: Array[Record]) -> void:
	for child in node.get_children():
		if child is Record:
			out.append(child)
		_gather(child, out)


func _ready() -> void:
	_show_map()


func _show_map() -> void:
	if _map != null:
		_map.queue_free()
		_map = null
	update_configuration_warnings()
	if not is_node_ready() or own_map() == null:
		return
	_map = Node3D.new()
	add_child(_map, false, INTERNAL_MODE_FRONT)
	_map.add_child(_drawn(own_map().mesh, MapFile.ORIGIN))
	if show_walked and own_map().ground != null:
		_map.add_child(_drawn(_walked_mesh(own_map().ground), Vector3.ZERO))


static func _drawn(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	return node


static func _walked_mesh(ground: TriangleMesh) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.8, 0.3, 0.35) # (as AreaData's floors)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for corner in ground.get_faces():
		surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


# An area of the disc's has none of these to choose
func _validate_property(property: Dictionary) -> void:
	if property.name in ["title", "map_file", "light", "title_file", "sounds", "music"] and not own:
		property.usage = PROPERTY_USAGE_NONE
	elif property.name in ["light_colour", "brightness", "sight"] and number == AreaData.SHARED:
		property.usage = PROPERTY_USAGE_NONE
	elif property.name == "events_off" and (own or number == AreaData.SHARED):
		property.usage = PROPERTY_USAGE_NONE
	elif property.name in ["sounds", "music"]:
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(AreaData.areas().map(func(area: Dictionary) -> String:
				return "%s:%d" % [String(area.title).capitalize().replace(",", " "), area.area]))


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if area_data().problem != "":
		out.append(area_data().problem)
	if own and own_map() == null and pieces().is_empty() and records().all(func(record: Record) -> bool: return record.list != "blocks"):
		out.append("It has no map: choose a glTF file for it (Map File), or copy pieces of the game's areas into it.")
	elif own_map() != null:
		out.append_array(own_map().notes)
		if own_map().problem != "":
			out.append(own_map().problem)
	if own and not has_node(START):
		out.append("Add a Marker3D called Start on the floor where the player comes in, turned as a camera would be.")
	return out
