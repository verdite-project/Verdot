## The game's space and Godot's. The game: 4096 units a cell, y down, 4096 to a turn. Godot: a metre is 1000 units (the
## player's eyes are 1.6 over the floor), y up. A half turn about x between them.
@tool
extends RefCounted

const UNITS := 1000.0 # to a metre
const AXES := Vector3(1, -1, -1)
const TURN := 4096
const EYES := 1.6 # metres over the floor


static func position_to_godot(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2]) * AXES / UNITS


static func position_to_game(at: Vector3) -> Array:
	return [roundi(at.x * UNITS), roundi(-at.y * UNITS), roundi(-at.z * UNITS)]


## A creature's or an object's
static func facing_to_godot(facing: float) -> Vector3:
	return Vector3(0, -_radians(facing), 0)


static func facing_to_game(basis: Basis) -> int:
	return _units(-basis.orthonormalized().get_euler().y)


## An item's three (the game turns about z, then y, then x)
static func rotation_to_godot(turns: Array) -> Basis:
	return Basis.from_euler(Vector3(_radians(turns[0]), -_radians(turns[1]), -_radians(turns[2])), EULER_ORDER_XYZ)


static func rotation_to_game(basis: Basis) -> Array:
	var turns := basis.orthonormalized().get_euler(EULER_ORDER_XYZ)
	return [_units(turns.x), _units(-turns.y), _units(-turns.z)]


## A map block's quarter turns
static func block_turn_to_godot(turn: int) -> Vector3:
	return Vector3(0, (turn & 3) * PI / 2, 0)


static func block_turn_to_game(basis: Basis) -> int:
	return roundi(basis.orthonormalized().get_euler().y / (PI / 2)) & 3


## The nearest place a block can be: on the cells' corners, its height in steps
static func on_cells(at: Vector3) -> Vector3:
	const STEPS := Vector3(4.096, 0.128, 4.096)
	return (at / STEPS).round() * STEPS


## Puts a node that was moved where a block can be, turned as given
static func keep_on_cells(node: Node3D, turned: Basis) -> void:
	var place := Transform3D(turned, on_cells(node.position))
	if node.transform.is_equal_approx(place):
		return
	node.set_notify_transform(false)
	node.transform = place
	node.set_notify_transform(true)


## The player's, looking as a camera of Godot's does
static func heading_to_game(camera: Basis) -> int:
	return _units(camera.get_euler().y)


static func heading_to_godot(heading: float) -> Vector3:
	return Vector3(0, _radians(heading), 0)


static func _radians(units: float) -> float:
	return units * TAU / TURN


static func _units(radians: float) -> int:
	return posmod(roundi(radians * TURN / TAU), TURN)
