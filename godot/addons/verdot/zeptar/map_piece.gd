## A glTF file's map put into an area, beside what is there: its walls are solid and its floors walked on. It lies on the
## game's cells, 4.096 m apart, its height in steps of 0.128 m.
@tool
extends Node3D

const MapFile := preload("map_making/map_file.gd")
const NewKinds := preload("new_kinds.gd")
const Space := preload("space.gd")
const FOLDER := "pieces"

@export_file("*.glb", "*.gltf") var map_file := "": ## The glTF file it is made from
	set(file):
		map_file = file
		_draw()

var _drawn: MeshInstance3D


## The folder in the mod with what is made of a glTF file
static func files_of(file: String) -> String:
	return "%s/%s" % [FOLDER, NewKinds.key_for(file.trim_prefix("res://").get_basename().replace("/", "_"), [], "piece")]


## As in "pieces" of the mod's file (Zeptar's docs/MODS.md "The map"); `at`: where it is in the area
func to_json(at: Vector3) -> Dictionary:
	return {"files": files_of(map_file), "map_file": map_file, "position": Space.position_to_game(Space.on_cells(at))}


func take(given: Dictionary) -> void:
	position = Space.position_to_godot(given.position)
	map_file = given.get("map_file", "")


## How far along a ray (in this node's space) what is walked on is first met; INF when it is not
func distance_along(from: Vector3, direction: Vector3) -> float:
	var ground: TriangleMesh = _map().ground if _map() != null else null
	var hit := ground.intersect_ray(from + MapFile.ORIGIN, direction) if ground != null else {}
	return (from + MapFile.ORIGIN).distance_to(hit.position) if not hit.is_empty() else INF


func _map() -> MapFile:
	return MapFile.of(map_file) if FileAccess.file_exists(map_file) else null


func _ready() -> void:
	set_notify_transform(true)
	_draw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		Space.keep_on_cells(self, Basis.IDENTITY)


func _draw() -> void:
	update_configuration_warnings()
	if not is_node_ready():
		return
	if _drawn == null:
		_drawn = MeshInstance3D.new()
		add_child(_drawn, false, INTERNAL_MODE_FRONT)
		set_meta("_edit_group_", true) # (a click on what is drawn picks this node)
	_drawn.mesh = _map().mesh if _map() != null else null


func _get_configuration_warnings() -> PackedStringArray:
	if _map() == null:
		return ["Choose the glTF file it is made from (Map File)."]
	return _map().notes + (PackedStringArray([_map().problem]) if _map().problem != "" else PackedStringArray())
