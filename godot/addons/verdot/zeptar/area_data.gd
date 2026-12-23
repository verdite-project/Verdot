## An area as zeptar --area-export wrote it (area.json and area.glb in the cache folder): its lists as the disc has them,
## what their fields are, names, and the models. Read only; the edited area is the scene.
@tool
extends RefCounted

const Space := preload("space.gd")
const PosedMesh := preload("models/posed_mesh.gd")
const CACHE := "res://.zeptar" # (Godot leaves a folder with a dot alone)
const SHARED := -1                  # not an area: the kinds of item and object all areas share
const NEW := 100                    # what every area of the mod's own with a name starts from: nothing
const NOTHING := 0xFFFF        # an item's or a kind's number for none
## Worked out from where the node stands, so not in the Inspector
const PLACED: Array[String] = ["position", "cell", "offset", "block", "y_offset", "facing", "rotation"]
const PLACED_LISTS: Array[String] = ["creatures", "objects", "items"] # what can be moved, added and taken away

static var _read_files := {} # glTF file -> [when it was written, Mesh or null]
static var _read := {} # area number -> AreaData, shared by all that show it

var number := 0
var title := ""
var problem := "" # why nothing was read, "" when it was

var _json := {}
var _models := {} # node name in area.glb -> Mesh
var _ground := {} # a part -> TriangleMesh of what is walked on, made when first asked for


static func folder_of(area: int) -> String:
	return "%s/%03d" % [CACHE, maxi(area, 0)] # (each area's file has the shared lists too)


static func is_exported(area: int) -> bool:
	return FileAccess.file_exists(folder_of(area) + "/area.json") and FileAccess.file_exists(folder_of(area) + "/area.glb")


## An area of the disc, once it was taken from it (game.gd). Its `problem` says when it could not be read.
static func of(area: int) -> RefCounted:
	if not _read.has(area) or _read[area].problem != "":
		_read[area] = new(area)
	return _read[area]


static func forget_all() -> void:
	_read.clear()


func _init(area: int) -> void:
	number = area
	if not is_exported(area):
		problem = "Area %d is not taken from your disc yet. Open it from the Verdot dock." % area
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder_of(area) + "/area.json"))
	if not read is Dictionary or read.get("format") != 1.0:
		problem = "Area %d's files in %s are not this plugin's. Open it again from the Verdot dock." % [area, CACHE]
		return
	_json = read
	title = _json.title if area != SHARED else "Items and Kinds"
	_read_models()


func count(list: String) -> int:
	return _json.lists[list].records.size()


## The shared kinds' has no kinds of creature: those shown with them are the mod's
func has_list(list: String) -> bool:
	return number != SHARED or list != "creature_types"


## False for a place in the list nothing is in
func has(list: String, index: int) -> bool:
	return index >= 0 and index < count(list) and _json.lists[list].records[index] != null


## A record as the disc has it: field name -> number, or an array of them. {} when there is none.
func record(list: String, index: int) -> Dictionary:
	return _json.lists[list].records[index] if has(list, index) else {}


## A thing with nothing special about it, for one that is a copy of none: as Zeptar begins it (Area::begin)
func plain(list: String) -> Dictionary:
	var out := {}
	for field: String in fields(list):
		var count := int(fields(list)[field].count)
		out[field] = 0
		if count > 1:
			out[field] = []
			out[field].resize(count)
			out[field].fill(0)
	out["position"] = [0, 0, 0]
	if list == "creatures":
		out.spawn_chance = 100
		out.drop_items = [NOTHING, NOTHING, NOTHING]
	return out


## Field name -> {type, count}
func fields(list: String) -> Dictionary:
	return _json.lists[list].fields


## The lists a scene of it shows
func edited_lists() -> Array:
	return ["item_types", "creature_types", "object_types", "magic"] if number == SHARED else ["creatures", "objects", "items", "creature_types", "blocks"]


## How many of the list the area can hold
func room(list: String) -> int:
	return int(_json.lists[list].room)


## How many new things of the list it has room for, once those numbered `removed` are taken out. New creatures come after
## all the disc's; other things take the places nothing is in (some lists have more beyond, for things of the game's alone).
func room_for_new(list: String, removed: Array) -> int:
	if room(list) > count(list):
		return room(list) - count(list)
	return range(room(list)).filter(func(index: int) -> bool: return not has(list, index) or removed.has(index)).size()


## The numbers of a list's things by a field's value: value -> the first with it
func first_with(list: String, field: String) -> Dictionary:
	var out := {}
	for index in count(list):
		if has(list, index):
			out.get_or_add(int(record(list, index)[field]), index)
	return out


## What a thing is, for its node and label: "SKELETON", "Object 38". `index`: its number, for the shared kinds
func name_of(list: String, values: Dictionary, index := -1) -> String:
	match list:
		"item_types":
			return item_name(index)
		"object_types":
			return "Object %d" % index
		"magic":
			return magic_name(index)
		"creatures":
			return creature_type_name(int(values.type))
		"creature_types":
			return creature_name(int(values.kind))
		"objects":
			return "Object %d" % values.type
		"items":
			return item_name(int(values.item))
	return "Block"


func creature_type_name(type: int) -> String:
	return creature_name(int(record("creature_types", type).get("kind", NOTHING)))


func creature_name(kind: int) -> String:
	return _json.names.creatures.get(str(kind), "Creature")


func item_name(item: int) -> String:
	return "None" if item == NOTHING else _json.names.items.get(str(item), "Item %d" % item)


## The player's (0 to 17) have names, some none; after them bows' shots and what creatures attack with
func magic_name(magic: int) -> String:
	const FIRST_SHOT := 44
	const FIRST_OF_CREATURES := 48
	return _json.names.magic.get(str(magic), "Bow Shot" if magic >= FIRST_SHOT and magic < FIRST_OF_CREATURES
			else "Creatures' Magic" if magic >= FIRST_OF_CREATURES else "Unused Magic")


## The magics (0 to 17) a ring lets the player use; [] for what is no ring
func spells(item: int) -> Array:
	return _json.rings.get(str(item), []).map(func(magic: float) -> int: return int(magic))


func is_ring(item: int) -> bool:
	return _json.rings.has(str(item))


## Numbers of the creatures', items' or magics' names, for a choice
func named(what: String) -> Array:
	return _json.names[what].keys().map(func(key: String) -> int: return int(key))


## The node in area.glb a thing is drawn with; no such node when it has no model
func model_name(list: String, values: Dictionary) -> String:
	match list:
		"blocks":
			return "part_%d" % values.part
		"creatures":
			return "creature_%d" % values.type
		"objects":
			return "object_%d" % values.type
		"items":
			return "item_%d" % record("item_types", int(values.item)).get("model", -1)
	return ""


## The numbers of the kinds ("object", "creature", "item") there is a model of here
func modelled(kind: String) -> Array:
	return _models.keys().filter(func(node: String) -> bool: return node.begins_with(kind + "_")).map(
			func(node: String) -> int: return int(node.get_slice("_", 1)))


## The disc's areas: [{area, title}]
static func areas() -> Array:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(CACHE + "/areas.json")) if FileAccess.file_exists(CACHE + "/areas.json") else null
	return read if read is Array else []


## null when there is no such model
func model(node_name: String) -> Mesh:
	return _models.get(node_name)


## A glTF file of the project's as one mesh, standing as it does without an animation; null when it cannot be read
static func model_in(file: String) -> Mesh:
	var stamp := FileAccess.get_modified_time(file)
	if not _read_files.has(file) or _read_files[file][0] != stamp:
		_read_files[file] = [stamp, PosedMesh.new(ProjectSettings.globalize_path(file)).as_mesh()]
	return _read_files[file][1]


## How far along a ray (Godot's space) what is walked on is first met; INF when it is not
func distance_along(from: Vector3, direction: Vector3) -> float:
	var nearest := INF
	for index in count("blocks"):
		var block := record("blocks", index)
		var ground := _ground_of(int(block.part)) if not block.is_empty() else null
		if ground == null:
			continue
		var place := Transform3D(Basis.from_euler(Space.block_turn_to_godot(int(block.turn))),
				Space.position_to_godot(block.position)).affine_inverse()
		var hit := ground.intersect_ray(place * from, place.basis * direction)
		if not hit.is_empty():
			nearest = minf(nearest, (place * from).distance_to(hit.position))
	return nearest


func _ground_of(part: int) -> TriangleMesh:
	if not _ground.has(part):
		var mesh := model("walked_%d" % part)
		_ground[part] = mesh.generate_triangle_mesh() if mesh != null else null
	return _ground[part]


func _read_models() -> void:
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED # (never written into the project)
	var document := GLTFDocument.new()
	var error := document.append_from_file(folder_of(number) + "/area.glb", state)
	if error != OK:
		problem = "Area %d's models cannot be read: %s" % [number, error_string(error)]
		return
	var scene := document.generate_scene(state)
	for node in scene.find_children("*", "", true, false):
		if node is ImporterMeshInstance3D:
			_models[str(node.name)] = node.mesh.get_mesh()
		elif node is MeshInstance3D:
			_models[str(node.name)] = node.mesh
	for mesh: Mesh in _models.values():
		for surface in mesh.get_surface_count():
			_finish_material(mesh.surface_get_material(surface))
	scene.free()


# What glTF cannot say is in the material's name (zeptar's docs/AREA_FILES.md)
func _finish_material(material: BaseMaterial3D) -> void:
	const WALKED := {"floor": Color(0.2, 0.8, 0.3, 0.35), "wall": Color(0.9, 0.5, 0.1, 0.35),
			"ceiling": Color(0.6, 0.6, 0.6, 0.2), "water": Color(0.1, 0.4, 1.0, 0.4), "hazard": Color(1.0, 0.1, 0.1, 0.5)}
	var look := material.resource_name
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if look.begins_with("added"):
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	elif look.begins_with("mixed"):
		material.albedo_color.a = 0.5
	elif look.begins_with("walked_"):
		material.albedo_color = WALKED.get(look.trim_prefix("walked_").get_slice("_", 0), Color(1, 1, 1, 0.3))
