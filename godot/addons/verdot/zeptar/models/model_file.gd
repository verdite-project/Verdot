## A glTF file made into a model of Shadow Tower's: the two members its archive has for one, the model and its textures.
##
## A creature's animations become poses of the whole mesh, which the game blends between, so any skeleton will do. The
## game's creatures play their animations by number: one whose name starts with a number ("3 Walk") is that one, the
## others take the numbers left in the file's order, and a number that is missing stands still as 0 begins.
@tool
extends RefCounted

const PosedMesh := preload("posed_mesh.gd")
const TextureSheet := preload("texture_sheet.gd")

## What a kind of model can have. `sheet`: its texture's size in pixels; `poses`: animations; `bytes`: of the model with
## its poses.
const ITEM := {"sheet": Vector2i(128, 128), "poses": false, "bytes": 48 << 10}
## In the hand: the grip at the origin, the blade up, its edge or head to +X, and the arm takes the rest of the room
const HELD := {"sheet": Vector2i(128, 128), "poses": false, "bytes": 10 << 10}
const OBJECT := {"sheet": Vector2i(128, 128), "poses": true, "bytes": 64 << 10}
const CREATURE := {"sheet": Vector2i(256, 128), "poses": true, "bytes": 128 << 10}

## What flies when a magic is cast, its front to -Z. The game's room for a magic's models is 16 KB, with those the magic keeps.
const SHOT := {"sheet": Vector2i(128, 128), "poses": false, "bytes": 7 << 10}
## The size a magic of the disc's gives its model as it leaves the hand (player_fire_magic_shot): the file's is made up for it
const SHOT_SIZES := {1: 0.25, 3: 0.125, 4: 2.0, 6: 0.75, 7: 0.25, 9: 0.1875, 10: 0.5, 12: 0.5, 13: 2.0, 15: 0.25, 16: 0.25}

const NOWHERE := Vector2i(0, 512) # in the video memory, under its end: Zeptar finds the picture a place
const ANY_PALETTE := 0x8000       # (a face's texture words, until then)
const ANY_PAGE := 0x880

const MOST_POINTS := 2000 # (the game has room for 2048 in one mesh)
const UNITS := 1000.0     # to a metre
const CLIPS := 64         # numbers of animations there are places for
const MOST_POSES := 255
const POSES_PER_S := 10.0
const FACE_BYTES := 24
const POINT_BYTES := 8

var problem := ""              # why there is no model, "" when there is one
var notes := PackedStringArray() # what is not as in the file
var model := PackedByteArray()
var textures := PackedByteArray()

var _mesh: PosedMesh
var _numbers := PackedInt32Array() # a point of the file -> of the model
var _poses: Array[PackedVector3Array] = [] # the model's points; the first is how the model is without an animation
var _clips := {} # number -> the numbers of its poses in order


## The kind of model that a magic like this one of the disc's has
static func shot_of(like: int) -> Dictionary:
	return SHOT.merged({"size": 1.0 / SHOT_SIZES.get(like, 1.0)})


## The model and its picture
func contents() -> Array:
	return [model, textures]


func _init(path: String, kind: Dictionary) -> void:
	_mesh = PosedMesh.new(ProjectSettings.globalize_path(path))
	problem = _mesh.problem
	if problem != "":
		return
	var file_poses := _read_poses(kind)
	_join_points(file_poses)
	if _poses[0].size() > MOST_POINTS:
		problem = "%s has %d points; the game has room for %d. Simplify it (Blender: Decimate)." % [path.get_file(), _poses[0].size(), MOST_POINTS]
		return
	var sheet := TextureSheet.new(_mesh.materials, kind.sheet)
	if sheet.shrunk < 1.0:
		notes.append("%s: its pictures are made %d%% of their size to fit in %d by %d pixels." % [path.get_file(), roundi(sheet.shrunk * 100),
				kind.sheet.x, kind.sheet.y])
	if _mesh.has_vertex_colours:
		_note("%s has colours painted on its points, which the game has not: only its pictures and materials are used." % path.get_file())
	textures = _with_room(_tim(sheet))
	var mesh := _mesh_bytes(sheet)
	model = _with_room(_animated(mesh) if kind == CREATURE or _moves() else _still(mesh))
	if model.size() > kind.bytes:
		problem = "%s takes %d KB as a model of the game's; %d is the most. Give it fewer points or animations." % [path.get_file(), model.size() >> 10, kind.bytes >> 10]


# ---- Poses -----------------------------------------------------------------------------------------------------------

# Every pose of the file's points, as many as there are bytes for; fills _clips
func _read_poses(kind: Dictionary) -> Array[PackedVector3Array]:
	var numbered := _numbered_animations() if kind.poses else {}
	if numbered.is_empty():
		_clips = {0: [0]}
		return [Transform3D(Basis.from_scale(Vector3.ONE * kind.get("size", 1.0))) * _mesh.points_at(-1, 0.0)]
	var seconds := 0.0
	for animation: int in numbered.values():
		seconds += _mesh.animations[animation].length
	var points := mini(_distinct(_mesh.points_at(numbered.values()[0], 0.0)), MOST_POINTS)
	var room: int = kind.bytes - _mesh.triangles.size() * FACE_BYTES * 2 - points * POINT_BYTES * 2
	var most := clampi(room / (points * POINT_BYTES) - numbered.size() * 2, numbered.size(), MOST_POSES - numbered.size() * 2)
	var per_s := minf(POSES_PER_S, most / maxf(seconds, 0.01))
	if per_s < POSES_PER_S * 0.5:
		notes.append("There is room for %.1f poses a second of its animations; fewer points give smoother ones." % per_s)
	var out: Array[PackedVector3Array] = []
	for number: int in numbered:
		var length := _mesh.animations[numbered[number]].length
		var steps := maxi(1, roundi(length * per_s))
		var poses := []
		for step in steps + 1:
			var pose := _mesh.points_at(numbered[number], length * step / steps)
			var same := out.find(pose)
			if same < 0:
				same = out.size()
				out.append(pose)
			poses.append(same)
		_clips[number] = poses
	return out


# Number -> which of the file's, the lowest number first
func _numbered_animations() -> Dictionary:
	var out := {}
	var others := []
	for i in _mesh.animations.size():
		var start := RegEx.create_from_string("^\\d+").search(_mesh.animation_names[i])
		if start != null and int(start.get_string()) < CLIPS and not out.has(int(start.get_string())):
			out[int(start.get_string())] = i
		else:
			others.append(i)
	for i: int in others:
		var number := 0
		while out.has(number):
			number += 1
		if number < CLIPS:
			out[number] = i
	out.sort()
	return out


static func _distinct(points: PackedVector3Array) -> int:
	var seen := {}
	for point in points:
		seen[_to_units(point)] = true
	return seen.size()


# Points that are together in every pose are one of the model's
func _join_points(file_poses: Array[PackedVector3Array]) -> void:
	var seen := {}
	_poses.resize(file_poses.size())
	for i in file_poses[0].size():
		var places := []
		for pose in file_poses:
			places.append(_to_units(pose[i]))
		if not seen.has(places):
			seen[places] = seen.size()
			for p in _poses.size():
				_poses[p].append(Vector3(places[p]))
		_numbers.append(seen[places])


# The game's axes: y down
static func _to_units(point: Vector3) -> Vector3i:
	return Vector3i((Vector3(point.x, -point.y, -point.z) * UNITS).round()).clampi(-32768, 32767)


func _moves() -> bool:
	return _poses.size() > 1


# ---- The game's formats ----------------------------------------------------------------------------------------------

# The mesh: a header, one part's header, its faces, points and normals (Zeptar's port/area_file/area_models.cpp)
func _mesh_bytes(sheet: TextureSheet) -> PackedByteArray:
	const PART_HEADER := 40
	const SEE_THROUGH := 2 # (of the PS1's drawing command)
	var normals := {} # the game's -> its number
	var faces := StreamPeerBuffer.new()
	var count := 0
	for triangle in _mesh.triangles:
		var material := _mesh.materials[triangle.material]
		var code := SEE_THROUGH if TextureSheet.is_mixed(material) else 0
		# (the game's faces go around as Godot's do)
		var orders := [[0, 1, 2], [2, 1, 0]] if material.cull_mode == BaseMaterial3D.CULL_DISABLED else [[0, 1, 2]]
		for side in orders.size():
			var uvs := _pixels_of(triangle, orders[side], sheet)
			for word: int in [uvs[0], ANY_PALETTE, uvs[1], ANY_PAGE, uvs[2], code << 8]:
				faces.put_u16(word)
			for i: int in orders[side]:
				var normal := Vector3i((triangle.corners[i].normal * Vector3(1, -1, -1) * 4096.0 * (1 if side == 0 else -1)).round())
				faces.put_u16(int(normals.get_or_add(normal, normals.size())) * POINT_BYTES)
				faces.put_u16(_numbers[triangle.corners[i].point] * POINT_BYTES)
			count += 1
	var out := StreamPeerBuffer.new()
	for word: int in [65, 0, 1]:
		out.put_u32(word)
	var points_at := PART_HEADER + faces.get_size()
	var normals_at := points_at + _poses[0].size() * POINT_BYTES
	for word: int in [points_at, _poses[0].size(), normals_at, normals.size(), PART_HEADER, count]:
		out.put_u32(word)
	for word: int in [0, count, 0, 0, 0, 0, 0, 0]: # (how many of each kind of face)
		out.put_u16(word)
	out.put_data(faces.data_array)
	for point in _poses[0]:
		_put_point(out, Vector3i(point))
	for normal: Vector3i in normals:
		_put_point(out, normal)
	return out.data_array


# The three corners' texture coordinates, moved by whole pictures to where the picture is
func _pixels_of(triangle: PosedMesh.Triangle, order: Array, sheet: TextureSheet) -> Array:
	var low := Vector2.INF
	for corner in triangle.corners:
		low = low.min(corner.uv)
	return order.map(func(i: int) -> int:
			var uv := triangle.corners[i].uv - low.floor()
			if uv.x > 1.001 or uv.y > 1.001:
				_note("A picture is repeated across a triangle, which the game cannot do: cut the triangle, or draw it repeated.")
			var pixel := sheet.pixel_of(triangle.material, uv)
			return pixel.x | pixel.y << 8)


func _note(text: String) -> void:
	if not notes.has(text):
		notes.append(text)


static func _put_point(out: StreamPeerBuffer, point: Vector3i) -> void:
	for value: int in [point.x, point.y, point.z, 0]:
		out.put_16(value)


# (a file without animations has only the first 12 bytes of the header)
static func _still(mesh: PackedByteArray) -> PackedByteArray:
	const HEADER := 12
	var out := StreamPeerBuffer.new()
	for word: int in [HEADER + mesh.size(), 0, HEADER]:
		out.put_u32(word)
	return out.data_array + mesh


# Header, the clips' places, the clips (a count and its keys' places), the keys (length in 4096ths of the clip, the pose
# it goes to, the one it comes from), the poses' places, the mesh, the poses as steps from the mesh's points
func _animated(mesh: PackedByteArray) -> PackedByteArray:
	const HEADER := 20
	const WHOLE := 4096
	var clips := StreamPeerBuffer.new()
	var places := {}
	var data_at := HEADER + CLIPS * 4
	for number: int in _clips:
		var poses: Array = _clips[number]
		var keys := maxi(poses.size() - 1, 1)
		places[number] = data_at + clips.get_size()
		clips.put_u32(keys)
		for key in keys:
			clips.put_u32(places[number] + 4 + keys * 4 + key * 4)
		for key in keys:
			clips.put_u16(WHOLE * (key + 1) / keys - WHOLE * key / keys)
			clips.put_u8(poses[mini(key + 1, poses.size() - 1)])
			clips.put_u8(poses[key])
	var frames_at := data_at + clips.get_size()
	var mesh_at := frames_at + _poses.size() * 4
	var out := StreamPeerBuffer.new()
	out.put_u32(mesh_at + mesh.size() + _poses.size() * _poses[0].size() * POINT_BYTES)
	for word: int in [CLIPS, mesh_at, frames_at, HEADER]:
		out.put_u32(word)
	var first: int = places[places.keys().min()]
	for number in CLIPS:
		out.put_u32(places.get(number, first))
	out.put_data(clips.data_array)
	for pose in _poses.size():
		out.put_u32(mesh_at + mesh.size() + pose * _poses[0].size() * POINT_BYTES)
	out.put_data(mesh)
	for pose in _poses:
		for i in pose.size():
			_put_point(out, Vector3i(pose[i] - _poses[0][i]).clampi(-32768, 32767))
	return out.data_array


# A word more: the game's checksum goes in the last word of the sectors a member fills, and a picture file ends at a 0
static func _with_room(member: PackedByteArray) -> PackedByteArray:
	member.resize(member.size() + 4)
	return member


# The PlayStation's picture file: a palette and the pixels
static func _tim(sheet: TextureSheet) -> PackedByteArray:
	const BLOCK_HEADER := 12
	var out := StreamPeerBuffer.new()
	out.put_u32(0x10)
	out.put_u32(9) # (256 colours, with its palette)
	for block: Array in [[Vector2i(TextureSheet.COLOURS, 1), sheet.palette], [Vector2i(sheet.size.x / 2, sheet.size.y), sheet.pixels]]:
		out.put_u32(BLOCK_HEADER + block[1].size())
		for word: int in [NOWHERE.x, NOWHERE.y, block[0].x, block[0].y]:
			out.put_u16(word)
		out.put_data(block[1])
	return out.data_array
