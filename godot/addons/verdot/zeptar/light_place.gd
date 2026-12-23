## A place in an area with a light of its own: around the player while they are there, less and less further out. What it does not
## change is as in the rest of the area; where two meet, the later one in the scene counts more.
@tool
extends Node3D

const LightShare := preload("light_share.gd")
const Space := preload("space.gd")

@export_range(0.0, 100.0, 0.1, "or_greater", "suffix:m") var reach := 4.0: ## All of it is there so near this node
	set(to):
		reach = to
		_draw()
@export_range(0.0, 100.0, 0.1, "or_greater", "suffix:m") var fade := 4.0 ## Over how far beyond its reach it ends
@export_group("Light", "light_")
@export var light_changes := true
@export_color_no_alpha var light_colour := Color.WHITE: ## What the light is multiplied by: white leaves it as it is
	set(to):
		light_colour = to
		_draw()
@export_range(0.0, 4.0, 0.05) var light_brightness := 1.0 ## 1 is as in the game's own areas
@export_group("Sight", "sight_")
@export var sight_changes := false
@export_range(0.25, 4.0, 0.05) var sight_share := 1.0 ## How far one sees before the dark; 1 is as in the game's own areas

var _ball: MeshInstance3D


## As in "lighting" of the mod's file (Zeptar's docs/MODS.md "Light"); `at`: where it is in the area
func to_json(at: Vector3) -> Dictionary:
	var out := {"position": Space.position_to_game(at), "reach": roundi(reach * Space.UNITS), "fade": roundi(fade * Space.UNITS)}
	if light_changes:
		out["light_percent"] = LightShare.percent(light_colour, light_brightness)
	if sight_changes:
		out["sight_percent"] = roundi(sight_share * 100)
	return out


func take(given: Dictionary) -> void:
	position = Space.position_to_godot(given.position)
	reach = given.reach / Space.UNITS
	fade = given.get("fade", given.reach) / Space.UNITS
	light_changes = given.has("light_percent")
	sight_changes = given.has("sight_percent")
	var light := LightShare.shown(given.get("light_percent", LightShare.AS_IT_IS))
	light_colour = light[0]
	light_brightness = light[1]
	sight_share = given.get("sight_percent", 100) / 100.0


func _ready() -> void:
	_draw()


func _draw() -> void:
	if not is_node_ready():
		return
	if _ball == null:
		_ball = MeshInstance3D.new()
		_ball.mesh = SphereMesh.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ball.mesh.material = material
		add_child(_ball, false, INTERNAL_MODE_FRONT)
	_ball.mesh.radius = maxf(reach, 0.1)
	_ball.mesh.height = _ball.mesh.radius * 2.0
	_ball.mesh.material.albedo_color = Color(light_colour, 0.15)
