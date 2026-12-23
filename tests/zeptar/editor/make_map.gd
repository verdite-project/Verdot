## A made-up map as a glTF file: a hall with a pool, a passage up a slope to a high room, and a pillar that is only seen.
## Everything is of flat pieces two metres wide, whose picture repeats.
@tool
extends RefCounted

const FLOOR := Color(0.55, 0.5, 0.42)
const WALL := Color(0.5, 0.3, 0.25)

static var _surfaces := {} # material -> SurfaceTool


static func write(path: String) -> Error:
	var root := Node3D.new()
	var stone := _picture("floor stone", FLOOR)
	var brick := _picture("brick", WALL)
	var water := StandardMaterial3D.new()
	water.resource_name = "water"
	water.albedo_color = Color(0.1, 0.35, 0.6, 0.5)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_surfaces = {}
	# the hall: 16 by 12 m, 6 high, with a hole of 4 by 4 and 1 deep
	for x in range(-8, 8, 2):
		for z in range(-6, 6, 2):
			var deep := -1.0 if x in [2, 4] and z in [-2, 0] else 0.0
			_flat(stone, Vector3(x, deep, z), 2.0)
			_flat(brick, Vector3(x, 6, z), 2.0, true)
	for y in 3:
		for i in range(-8, 8, 2):
			_wall(brick, Vector3(i, y * 2, -6), Vector3(2, 0, 0))
			if i != 0 or y > 0: # (the door to the passage)
				_wall(brick, Vector3(i + 2, y * 2, 6), Vector3(-2, 0, 0))
		for i in range(-6, 6, 2):
			_wall(brick, Vector3(-8, y * 2, i + 2), Vector3(0, 0, -2))
			_wall(brick, Vector3(8, y * 2, i), Vector3(0, 0, 2))
	for i in 2:
		_wall(brick, Vector3(2 + i * 2, -1, -2), Vector3(2, 0, 0), 1.0)
		_wall(brick, Vector3(4 + i * 2, -1, 2), Vector3(-2, 0, 0), 1.0)
		_wall(brick, Vector3(2, -1, i * 2), Vector3(0, 0, -2), 1.0)
		_wall(brick, Vector3(6, -1, -2 + i * 2), Vector3(0, 0, 2), 1.0)
	for x in 2:
		for z in 2:
			_flat(water, Vector3(2 + x * 2, -0.2, -2 + z * 2), 2.0)
	# the passage: 10 m on, 4 m up, to a room of 8 by 8
	for i in 5:
		var low := i * 0.8
		_quad(stone, [Vector3(0, low, 6 + i * 2), Vector3(2, low, 6 + i * 2), Vector3(2, low + 0.8, 8 + i * 2), Vector3(0, low + 0.8, 8 + i * 2)], Vector3.UP)
		_quad(brick, [Vector3(0, low + 2, 6 + i * 2), Vector3(2, low + 2, 6 + i * 2), Vector3(2, low + 2.8, 8 + i * 2), Vector3(0, low + 2.8, 8 + i * 2)], Vector3.DOWN)
		_quad(brick, [Vector3(0, low, 6 + i * 2), Vector3(0, low + 0.8, 8 + i * 2), Vector3(0, low + 2.8, 8 + i * 2), Vector3(0, low + 2, 6 + i * 2)], Vector3.RIGHT)
		_quad(brick, [Vector3(2, low, 6 + i * 2), Vector3(2, low + 0.8, 8 + i * 2), Vector3(2, low + 2.8, 8 + i * 2), Vector3(2, low + 2, 6 + i * 2)], Vector3.LEFT)
	for x in range(-2, 6, 2):
		for z in range(16, 24, 2):
			_flat(stone, Vector3(x, 4, z), 2.0)
			_flat(brick, Vector3(x, 8, z), 2.0, true)
	for y in 2:
		for i in 4:
			if i != 1 or y > 0:
				_wall(brick, Vector3(-2 + i * 2, 4 + y * 2, 16), Vector3(2, 0, 0))
			_wall(brick, Vector3(i * 2, 4 + y * 2, 24), Vector3(-2, 0, 0))
			_wall(brick, Vector3(-2, 4 + y * 2, 18 + i * 2), Vector3(0, 0, -2))
			_wall(brick, Vector3(6, 4 + y * 2, 16 + i * 2), Vector3(0, 0, 2))
	_add(root, "Halls")
	_surfaces = {}
	for side in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI / 2) * 0.4
		var along := out.rotated(Vector3.UP, PI / 2)
		_quad(stone, [Vector3(-4, 0, 0) + out + along, Vector3(-4, 0, 0) + out - along, Vector3(-4, 6, 0) + out - along, Vector3(-4, 6, 0) + out + along], out)
	_add(root, "Pillar-nocol")
	_surfaces = {}
	for side in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI / 2) * 0.5
		var along := out.rotated(Vector3.UP, PI / 2)
		_quad(water, [Vector3(-4, 0, 0) + out + along, Vector3(-4, 0, 0) + out - along, Vector3(-4, 3, 0) + out - along, Vector3(-4, 3, 0) + out + along], out)
	_add(root, "Pillar-colonly")
	return _written(root, path)


## Four cells beside each other with the same corner of two walls in them, each a quarter turn on from the one before
static func write_corners(path: String) -> Error:
	const CELL := 4.096
	var root := Node3D.new()
	var stone := _picture("floor stone", FLOOR)
	var brick := _picture("brick", WALL)
	for quarters in 4:
		_surfaces = {}
		_flat(stone, Vector3(-CELL, 0, -CELL) / 2, CELL)
		_wall(brick, Vector3(-CELL, 0, -CELL) / 2, Vector3(CELL, 0, 0), 4.0)
		_wall(brick, Vector3(-CELL / 2, 0, CELL / 2), Vector3(0, 0, -CELL), 2.0)
		_add(root, "Corner%d" % quarters)
		var node := root.get_child(quarters) as Node3D
		node.position.x = quarters * CELL
		node.rotation.y = quarters * PI / 2
	return _written(root, path)


## A floor and a wall that faces forward (+z), in a node mirrored left to right
static func write_mirrored(path: String) -> Error:
	var root := Node3D.new()
	_surfaces = {}
	_flat(_picture("floor stone", FLOOR), Vector3(-1, 0, -1), 2.0)
	_wall(_picture("brick", WALL), Vector3(-1, 0, -1), Vector3(2, 0, 0))
	_add(root, "Mirrored")
	(root.get_child(0) as Node3D).scale.x = -1
	return _written(root, path)


static func _written(root: Node3D, path: String) -> Error:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(root, state)
	root.free()
	_surfaces = {}
	return document.write_to_filesystem(state, path) if error == OK else error


static func _picture(name: String, colour: Color) -> StandardMaterial3D:
	const SIDE := 64
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y in SIDE:
		for x in SIDE:
			var joint := y % 16 == 0 or (x + (y / 16 % 2) * 16) % 32 == 0
			image.set_pixel(x, y, colour * (0.4 if joint else 0.85 + 0.15 * ((x * 7 + y * 13) % 8) / 8.0))
	var out := StandardMaterial3D.new()
	out.resource_name = name
	out.albedo_texture = ImageTexture.create_from_image(image)
	return out


static func _flat(material: Material, corner: Vector3, side: float, down := false) -> void:
	_quad(material, [corner, corner + Vector3(side, 0, 0), corner + Vector3(side, 0, side), corner + Vector3(0, 0, side)],
			Vector3.DOWN if down else Vector3.UP)


# From a corner on the floor along `way`; it faces to the left of that, seen from above
static func _wall(material: Material, corner: Vector3, way: Vector3, height := 2.0) -> void:
	_quad(material, [corner, corner + way, corner + way + Vector3(0, height, 0), corner + Vector3(0, height, 0)], way.cross(Vector3.UP).normalized())


static func _quad(material: Material, corners: Array, facing: Vector3) -> void:
	if not _surfaces.has(material):
		_surfaces[material] = SurfaceTool.new()
		_surfaces[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	var surface: SurfaceTool = _surfaces[material]
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var order := [0, 1, 2, 0, 2, 3] if normal.dot(facing) > 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		surface.set_normal(normal if normal.dot(facing) > 0.0 else -normal)
		surface.set_uv([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][i])
		surface.add_vertex(corners[i])


static func _add(root: Node3D, name: String) -> void:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := ArrayMesh.new()
	for material: Material in _surfaces:
		_surfaces[material].set_material(material)
		_surfaces[material].commit(mesh)
	node.mesh = mesh
	root.add_child(node)
	node.owner = root # (in the editor, a node of nobody is not written)
