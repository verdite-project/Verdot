## Writes a glTF file to try models with: a post 2 m tall on two bones that bends ("1 Bend") and hops ("Hop", which has no
## number), red below and with a white mark on its front (+z), and a see-through green board on top.
extends RefCounted

const HEIGHT_M := 2.0
const RINGS := 8


static func write(path: String) -> Error:
	var root := Node3D.new()
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	root.add_child(skeleton)
	skeleton.owner = root
	for bone in 2:
		skeleton.add_bone(["Low", "High"][bone])
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3.UP * HEIGHT_M / 2 * bone))
	skeleton.set_bone_parent(1, 0)
	skeleton.reset_bone_poses()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _post()
	skeleton.add_child(body)
	body.owner = root
	body.skin = skeleton.create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	var player := AnimationPlayer.new()
	root.add_child(player)
	player.owner = root
	var library := AnimationLibrary.new()
	library.add_animation("1 Bend", _bend())
	library.add_animation("Hop", _hop())
	player.add_animation_library("", library)
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var error := document.append_from_scene(root, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	root.free()
	return error


static func _post() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var post := SurfaceTool.new()
	post.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	for side in 4:
		var out: Vector3 = SIDES[side]
		var along := Vector3.UP.cross(out)
		for ring in RINGS:
			var corners := []
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]: # clockwise from the front
				var up := (ring + corner.y) / RINGS
				corners.append([(out + along * (corner.x * 2 - 1)) * 0.3 + Vector3.UP * up * HEIGHT_M, Vector2((side + corner.x) / 4, 1 - up), up])
			for i: int in [0, 1, 2, 0, 2, 3]:
				var high := clampf(corners[i][2] * 2 - 0.5, 0, 1)
				post.set_normal(out)
				post.set_uv(corners[i][1])
				post.set_bones(PackedInt32Array([0, 1, 0, 0]))
				post.set_weights(PackedFloat32Array([1 - high, high, 0, 0]))
				post.add_vertex(corners[i][0])
	post.index()
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = ImageTexture.create_from_image(_picture())
	post.set_material(skin)
	post.commit(mesh)
	var board := SurfaceTool.new()
	board.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
		board.set_normal(Vector3.BACK)
		board.set_uv(Vector2((corner.x + 1) / 2, 1 - corner.y))
		board.set_bones(PackedInt32Array([1, 0, 0, 0]))
		board.set_weights(PackedFloat32Array([1, 0, 0, 0]))
		board.add_vertex(Vector3(corner.x * 0.5, HEIGHT_M + corner.y * 0.5, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.2, 0.9, 0.2, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	board.set_material(glass)
	board.commit(mesh)
	return mesh


static func _picture() -> Image:
	var image := Image.create_empty(256, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 256:
			image.set_pixel(x, y, Color(0.9, 0.15, 0.1) if y > 64 else Color.from_hsv(0.6, 0.7, 0.3 + x / 400.0))
	image.fill_rect(Rect2i(16, 16, 32, 32), Color.WHITE) # (the front is the first quarter)
	return image


static func _bend() -> Animation:
	var out := Animation.new()
	out.length = 1.0
	var track := out.add_track(Animation.TYPE_ROTATION_3D)
	out.track_set_path(track, "Skeleton3D:High")
	for key: Array in [[0.0, 0.0], [0.5, 1.0], [1.0, 0.0]]:
		out.rotation_track_insert_key(track, key[0], Quaternion(Vector3.RIGHT, key[1]))
	return out


static func _hop() -> Animation:
	var out := Animation.new()
	out.length = 0.5
	var track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(track, "Skeleton3D:Low")
	for key: Array in [[0.0, 0.0], [0.25, 0.5], [0.5, 0.0]]:
		out.position_track_insert_key(track, key[0], Vector3.UP * key[1])
	return out
