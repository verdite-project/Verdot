## A glTF file's faces cut into the cells a map of Shadow Tower's is made of: 4.096 m wide and high. What is drawn is also
## cut where its picture repeats, which the PlayStation cannot do within a face.
##
## Names say what a face is besides being seen and walked on: "-colonly" in a node's name (not drawn, as Godot's own
## import has it) and "-nocol" (not walked on); a word of KINDS in a material's.
@tool
extends RefCounted

const PosedMesh := preload("../models/posed_mesh.gd")
const CELL := 4096
const MIDDLE := 64 * CELL # where the file's origin is in the game's world, on all three axes
const UNITS := 1000.0     # to a metre
const MOST_FACES := 60000

enum { FLOOR = 1, WALL = 2, CEILING = 4 }
const NOT_SOLID := 0x400
## What a floor does to who stands on or in it, by a word in its material's name (Zeptar's docs/AUTOMAP.md, "Face flags")
const KINDS := {"water": 0x40 | NOT_SOLID, "acid": 0x200 | NOT_SOLID, "poison": 0x100, "lava": 0x80, "fire": 0x80}

## A convex polygon, clockwise from the front, in the game's space
class Face:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var material := 0
	var flags := 0 # of a walked one

class Cell:
	var drawn: Array[Face] = []
	var walked: Array[Face] = []

var problem := ""
var materials: Array[BaseMaterial3D] = []
var mesh: ArrayMesh # what is drawn of it, uncut, where the file has it
var cells := {} # Vector3i -> Cell. Its box: 2048 units to all sides of the number * CELL, and CELL up from it


func _init(path: String) -> void:
	var file := PosedMesh.new(path)
	problem = file.problem
	if problem != "":
		return
	materials = file.materials
	var points := file.points_at(-1, 0.0)
	mesh = file.mesh_of(file.triangles.filter(func(triangle: PosedMesh.Triangle) -> bool:
			return not triangle.node_name.contains("-colonly") and not triangle.node_name.contains("-noimp")), points)
	var count := 0
	for whole in _joined(file.triangles, points):
		var node_name: String = whole.node_name
		if node_name.contains("-noimp"):
			continue
		for face: Face in _sides(whole.face):
			for part: Array in _in_cells(face):
				var cell: Cell = cells.get_or_add(part[0], Cell.new())
				if not node_name.contains("-nocol"):
					part[1].flags = _flags_of(part[1])
					cell.walked.append(part[1])
				if not node_name.contains("-colonly"):
					var pieces := _without_repeats(part[1], MOST_FACES - count)
					count += pieces.size()
					cell.drawn.append_array(pieces)
			if count >= MOST_FACES:
				problem = "%s has too many faces, or pictures that repeat too often: they are cut into more than %d." % [path.get_file(), MOST_FACES]
				return


static func to_game(point: Vector3) -> Vector3:
	return point * Vector3(1, -1, -1) * UNITS + Vector3.ONE * MIDDLE


# ---- Reading ---------------------------------------------------------------------------------------------------------

# [{face, node_name}]: two triangles that follow each other and make one flat, convex face are joined
static func _joined(triangles: Array[PosedMesh.Triangle], points: PackedVector3Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := 0
	while at < triangles.size():
		var face := _face_of(triangles[at], points)
		var next := triangles[at + 1] if at + 1 < triangles.size() else null
		if next != null and next.material == triangles[at].material and next.node_name == triangles[at].node_name \
				and _join(face, _face_of(next, points)):
			at += 1
		if normal_of(face) != Vector3.ZERO:
			out.append({"face": face, "node_name": triangles[at].node_name})
		at += 1
	return out


static func _face_of(triangle: PosedMesh.Triangle, points: PackedVector3Array) -> Face:
	var out := Face.new()
	out.material = triangle.material
	for corner in triangle.corners:
		out.points.append(to_game(points[corner.point]))
		out.normals.append(corner.normal * Vector3(1, -1, -1))
		out.uvs.append(corner.uv)
	return out


# Puts the corner of `other` that is not in `face` into it; false when the two are no face together
static func _join(face: Face, other: Face) -> bool:
	const NEAR := 0.5 # units
	const NEAR_UV := 0.001
	for edge in 3:
		var a := edge
		var b := (edge + 1) % 3
		for other_edge in 3:
			var c := other_edge
			var d := (other_edge + 1) % 3
			if not _same(face, a, other, d) or not _same(face, b, other, c):
				continue
			var tip := (other_edge + 2) % 3
			var third := (edge + 2) % 3
			if absf((other.points[tip] - face.points[a]).dot(normal_of(face))) > NEAR:
				return false
			# (the picture goes on over the shared edge as it was)
			var way := _in_plane(face, other.points[tip])
			var uv := face.uvs[0] + (face.uvs[1] - face.uvs[0]) * way.x + (face.uvs[2] - face.uvs[0]) * way.y
			if not uv.is_equal_approx(other.uvs[tip]) and uv.distance_to(other.uvs[tip]) > NEAR_UV:
				return false
			var points := PackedVector3Array([face.points[third], face.points[a], other.points[tip], face.points[b]])
			if not _is_convex(points, normal_of(face)):
				return false
			face.points = points
			face.normals = PackedVector3Array([face.normals[third], face.normals[a], other.normals[tip], face.normals[b]])
			face.uvs = PackedVector2Array([face.uvs[third], face.uvs[a], other.uvs[tip], face.uvs[b]])
			return true
	return false


static func _same(a: Face, i: int, b: Face, k: int) -> bool:
	return a.points[i].distance_to(b.points[k]) < 0.5 and a.uvs[i].distance_to(b.uvs[k]) < 0.001 and a.normals[i].dot(b.normals[k]) > 0.999


# `point` as steps along a triangle's two edges from its first corner
static func _in_plane(face: Face, point: Vector3) -> Vector2:
	var u := face.points[1] - face.points[0]
	var v := face.points[2] - face.points[0]
	var w := point - face.points[0]
	var below := u.dot(u) * v.dot(v) - u.dot(v) * u.dot(v)
	return Vector2(w.dot(u) * v.dot(v) - w.dot(v) * u.dot(v), w.dot(v) * u.dot(u) - w.dot(u) * u.dot(v)) / below


static func _is_convex(points: PackedVector3Array, normal: Vector3) -> bool:
	for i in points.size():
		var a := points[(i + 1) % points.size()] - points[i]
		var b := points[(i + 2) % points.size()] - points[(i + 1) % points.size()]
		if b.cross(a).dot(normal) <= 0.0:
			return false
	return true


## Out of the front of the face, by how its corners go around; zero for one without a surface
static func normal_of(face: Face) -> Vector3:
	var out := Vector3.ZERO
	for i in range(1, face.points.size() - 1):
		out += (face.points[i + 1] - face.points[0]).cross(face.points[i] - face.points[0])
	return out.normalized()


# A face that is seen from both sides is two
func _sides(face: Face) -> Array[Face]:
	if materials[face.material].cull_mode != BaseMaterial3D.CULL_DISABLED:
		return [face]
	var back := _with(face, face.points.duplicate(), face.normals.duplicate(), face.uvs.duplicate())
	back.points.reverse()
	back.normals.reverse()
	back.uvs.reverse()
	for i in back.normals.size():
		back.normals[i] = -back.normals[i]
	return [face, back]


func _flags_of(face: Face) -> int:
	const STEEPEST_FLOOR := 0.68 # of a normal's length upward (the disc's steepest: 0.7)
	var up := -normal_of(face).y
	if up < -STEEPEST_FLOOR:
		return CEILING
	if up < STEEPEST_FLOOR:
		return WALL
	var words := materials[face.material].resource_name.to_lower()
	for word: String in KINDS:
		if words.contains(word):
			return FLOOR | KINDS[word]
	return FLOOR


# ---- Cutting ---------------------------------------------------------------------------------------------------------

# [[Vector3i, Face]]
static func _in_cells(face: Face) -> Array:
	var out := []
	var normal := normal_of(face)
	for across in _slabs(face, func(point: Vector3, _uv: Vector2) -> float: return point.x / CELL + 0.5, normal.x):
		for along in _slabs(across[1], func(point: Vector3, _uv: Vector2) -> float: return point.z / CELL + 0.5, normal.z):
			for up in _slabs(along[1], func(point: Vector3, _uv: Vector2) -> float: return point.y / CELL, normal.y):
				out.append([Vector3i(across[0], up[0] + 1, along[0]), up[1]])
	return out


func _without_repeats(face: Face, most: int) -> Array[Face]:
	var out: Array[Face] = []
	if materials[face.material].albedo_texture == null:
		return [face]
	var low := face.uvs[0]
	var high := low
	for uv in face.uvs:
		low = low.min(uv)
		high = high.max(uv)
	if (high.x - low.x + 1.0) * (high.y - low.y + 1.0) > most:
		out.resize(maxi(most, 0)) # (too many: the caller says so)
		return out
	for across in _slabs(face, func(_point: Vector3, uv: Vector2) -> float: return uv.x, 0.0):
		for down in _slabs(across[1], func(_point: Vector3, uv: Vector2) -> float: return uv.y, 0.0):
			var piece: Face = down[1]
			for i in piece.uvs.size():
				piece.uvs[i] = (piece.uvs[i] - Vector2(across[0], down[0])).clamp(Vector2.ZERO, Vector2.ONE)
			out.append(piece)
	return out


# The face cut wherever `measure` (point, uv) is a whole number: [[the number under the piece, the piece]]. One that lies
# on such a border is on the side its front (`facing`) looks to.
static func _slabs(face: Face, measure: Callable, facing: float) -> Array:
	const ON := 0.0002 # (of a cell: under a unit)
	var out := []
	var rest := face
	while true:
		var values := PackedFloat32Array()
		var low := INF
		var high := -INF
		for i in rest.points.size():
			var value: float = measure.call(rest.points[i], rest.uvs[i])
			if absf(value - roundf(value)) < ON:
				value = roundf(value)
			values.append(value)
			low = minf(low, value)
			high = maxf(high, value)
		var number := floori(low)
		if high == low and low == number:
			out.append([number if facing >= 0.0 else number - 1, rest])
			return out
		if high <= number + 1:
			out.append([number, rest])
			return out
		out.append([number, _side_of(rest, values, number + 1, -1.0)])
		rest = _side_of(rest, values, number + 1, 1.0)
	return out


# What of the face is under (side -1) or over (1) the value `border`
static func _side_of(face: Face, values: PackedFloat32Array, border: float, side: float) -> Face:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in face.points.size():
		var next := (i + 1) % face.points.size()
		var here := (values[i] - border) * side
		var there := (values[next] - border) * side
		if here >= 0.0:
			points.append(face.points[i])
			normals.append(face.normals[i])
			uvs.append(face.uvs[i])
		if here * there < 0.0:
			# (from the same end whichever face asks, so that neighbours are cut at the same point)
			var forward := face.points[i] < face.points[next]
			var a := i if forward else next
			var b := next if forward else i
			var way := (border - values[a]) / (values[b] - values[a])
			points.append(face.points[a].lerp(face.points[b], way))
			normals.append(face.normals[a].lerp(face.normals[b], way).normalized())
			uvs.append(face.uvs[a].lerp(face.uvs[b], way))
	return _with(face, points, normals, uvs)


static func _with(face: Face, points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array) -> Face:
	var out := Face.new()
	out.points = points
	out.normals = normals
	out.uvs = uvs
	out.material = face.material
	out.flags = face.flags
	return out
