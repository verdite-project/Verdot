## A glTF file's triangles, and where its points are at any time of its animations (skeletons, moving nodes and blend
## shapes alike). Metres, y up, as Godot has them. Needs no scene tree.
@tool
extends RefCounted

## One corner of a triangle: `point` a number into what points_at() gives, `material` into `materials`
class FaceCorner:
	var point := 0
	var normal := Vector3.UP
	var uv := Vector2.ZERO

class Triangle:
	var corners: Array[FaceCorner] = []
	var material := 0
	var node_name := ""

var problem := "" # why the file cannot be used, "" when it can
var triangles: Array[Triangle] = [] # clockwise from the front, as Godot's are
var materials: Array[BaseMaterial3D] = []
var has_vertex_colours := false
var animations: Array[Animation] = []
var animation_names := PackedStringArray()

var _root: Node3D
var _tracks_from: Node # what the animations' paths start at
var _parts: Array[Dictionary] = [] # {node, skeleton (or null), skin, points, bones, weights, each, shapes}


func _init(path: String) -> void:
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED # (never written into the project)
	var document := GLTFDocument.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		problem = "%s cannot be read: %s" % [path.get_file(), error_string(error)]
		return
	_root = document.generate_scene(state)
	_tracks_from = _root
	for player: AnimationPlayer in _root.find_children("*", "AnimationPlayer", true, false):
		_tracks_from = player.get_node(player.root_node)
		for name in player.get_animation_list():
			if name != "RESET":
				animations.append(player.get_animation(name))
				animation_names.append(name)
	for node: Node3D in [_root] + _root.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D or node is ImporterMeshInstance3D:
			_add_part(node)
	if triangles.is_empty():
		problem = "%s has no triangles." % path.get_file()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _root != null:
		_root.free()


## Every point, `time_s` into an animation; animation < 0: as the file has it without one
func points_at(animation: int, time_s: float) -> PackedVector3Array:
	if animation >= 0:
		_pose(animations[animation], time_s)
	var out := PackedVector3Array()
	for part in _parts:
		out.append_array(_placed(part))
	return out


## As it stands in its first animation, or without one; null when it has no triangles
func as_mesh() -> ArrayMesh:
	if problem != "":
		return null
	return mesh_of(triangles, points_at(-1 if animations.is_empty() else 0, 0.0))


## Some of its triangles, with points_at()'s points
func mesh_of(some: Array[Triangle], points: PackedVector3Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for number in materials.size():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for triangle in some:
			if triangle.material == number:
				for corner in triangle.corners:
					surface.set_normal(corner.normal)
					surface.set_uv(corner.uv)
					surface.add_vertex(points[corner.point])
		surface.set_material(materials[number])
		surface.commit(out)
	return out


# ---- Reading ---------------------------------------------------------------------------------------------------------

func _add_part(node: Node3D) -> void:
	var mesh: Mesh = node.mesh.get_mesh() if node is ImporterMeshInstance3D else node.mesh
	if not mesh is ArrayMesh:
		return
	var skeleton: Skeleton3D = null
	if node.skin != null:
		skeleton = node.get_node_or_null(node.skeleton_path if node is ImporterMeshInstance3D else node.skeleton)
	for surface in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		has_vertex_colours = has_vertex_colours or arrays[Mesh.ARRAY_COLOR] != null
		var part := {"node": node, "skeleton": skeleton, "skin": node.skin, "points": points, "each": 0, "shapes": []}
		if skeleton != null and arrays[Mesh.ARRAY_BONES] != null:
			part.bones = arrays[Mesh.ARRAY_BONES]
			part.weights = arrays[Mesh.ARRAY_WEIGHTS]
			part.each = part.bones.size() / points.size()
		for shape: Array in mesh.surface_get_blend_shape_arrays(surface):
			part.shapes.append(shape[Mesh.ARRAY_VERTEX])
		part.shape_names = range(mesh.get_blend_shape_count()).map(func(i: int) -> StringName: return mesh.get_blend_shape_name(i))
		part.weights_now = PackedFloat32Array()
		part.weights_now.resize(part.shapes.size())
		_add_triangles(arrays, node.get_surface_override_material(surface) if node is MeshInstance3D else null,
				mesh.surface_get_material(surface), node.name, _in_scene(node).basis if part.each == 0 else Basis.IDENTITY)
		_parts.append(part)


func _add_triangles(arrays: Array, override: Material, own: Material, node_name: String, placed: Basis) -> void:
	var first := 0
	for part in _parts:
		first += part.points.size()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var used := override if override is BaseMaterial3D else own
	var material: BaseMaterial3D = used if used is BaseMaterial3D else StandardMaterial3D.new()
	if not materials.has(material):
		materials.append(material)
	# (what is square to a surface stays so in a node that is turned or stretched; one that is mirrored turns its faces around)
	var turn := placed.inverse().transposed() if placed.determinant() != 0.0 else Basis.IDENTITY
	var order := [0, 1, 2] if placed.determinant() >= 0.0 else [0, 2, 1]
	for at in range(0, indices.size() - 2, 3):
		var triangle := Triangle.new()
		triangle.material = materials.find(material)
		triangle.node_name = node_name
		var flat := (points[indices[at + 2]] - points[indices[at]]).cross(points[indices[at + 1]] - points[indices[at]]).normalized()
		for i: int in order:
			var corner := FaceCorner.new()
			corner.point = first + indices[at + i]
			corner.normal = (turn * (arrays[Mesh.ARRAY_NORMAL][indices[at + i]] if arrays[Mesh.ARRAY_NORMAL] != null else flat)).normalized()
			corner.uv = arrays[Mesh.ARRAY_TEX_UV][indices[at + i]] if arrays[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO
			triangle.corners.append(corner)
		triangles.append(triangle)


# ---- Posing ----------------------------------------------------------------------------------------------------------

func _pose(animation: Animation, time_s: float) -> void:
	for track in animation.get_track_count():
		var path := animation.track_get_path(track)
		var node := _tracks_from.get_node_or_null(NodePath(path.get_concatenated_names()))
		if node == null:
			continue
		var bone: int = node.find_bone(path.get_concatenated_subnames()) if node is Skeleton3D else -1
		match animation.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				var to := animation.position_track_interpolate(track, time_s)
				if bone >= 0:
					node.set_bone_pose_position(bone, to)
				else:
					node.position = to
			Animation.TYPE_ROTATION_3D:
				var to := animation.rotation_track_interpolate(track, time_s)
				if bone >= 0:
					node.set_bone_pose_rotation(bone, to)
				else:
					node.quaternion = to
			Animation.TYPE_SCALE_3D:
				var to := animation.scale_track_interpolate(track, time_s)
				if bone >= 0:
					node.set_bone_pose_scale(bone, to)
				else:
					node.scale = to
			Animation.TYPE_BLEND_SHAPE:
				var to := animation.blend_shape_track_interpolate(track, time_s)
				for part in _parts:
					var shape: int = part.shape_names.find(StringName(path.get_concatenated_subnames()))
					if part.node == node and shape >= 0:
						part.weights_now[shape] = to


func _placed(part: Dictionary) -> PackedVector3Array:
	var points: PackedVector3Array = part.points.duplicate()
	for shape: int in part.shapes.size():
		if part.weights_now[shape] != 0.0:
			for i in points.size():
				points[i] += (part.shapes[shape][i] - part.points[i]) * part.weights_now[shape]
	if part.each == 0:
		return _in_scene(part.node) * points
	var skeleton: Skeleton3D = part.skeleton
	var skin: Skin = part.skin
	var binds: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		binds.append(_in_scene(skeleton) * _bone_in_skeleton(skeleton, bone) * skin.get_bind_pose(bind))
	for i in points.size():
		var sum := Vector3.ZERO
		var weight := 0.0
		for k in range(i * part.each, (i + 1) * part.each):
			if part.weights[k] > 0.0:
				sum += binds[part.bones[k]] * points[i] * part.weights[k]
				weight += part.weights[k]
		if weight > 0.0:
			points[i] = sum / weight
	return points


static func _bone_in_skeleton(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var out := Transform3D.IDENTITY
	while bone >= 0:
		out = skeleton.get_bone_pose(bone) * out
		bone = skeleton.get_bone_parent(bone)
	return out


func _in_scene(node: Node3D) -> Transform3D:
	var out := node.transform
	var up := node.get_parent()
	while up is Node3D:
		out = up.transform * out
		up = up.get_parent()
	return out
