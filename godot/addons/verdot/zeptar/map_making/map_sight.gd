## Which of a map's cells are seen from each: rays from over a cell's floors to the faces of the others. What is seen
## from a cell without a floor is what is right around it: the game puts together what is seen from every cell a place
## belongs to.
@tool
extends RefCounted

const MapFaces := preload("map_faces.gd")
const EYES := 1600.0  # units over the floor
const CLEAR := 24.0   # how far a ray stays from the faces it begins and ends at
const MOST_POINTS := 10
const SLACK := 3 # cells: a view through a gap may pass that many of which no point is found
const NUMBER_BITS := 12 # room for a cell's number (map_file.gd has at most 512)

static var _around := _steps(-1, 1)
static var _near_by := _steps(-SLACK, SLACK)
static var _before := _steps(0, 1)

var seen: Array[PackedInt32Array] = [] # by cell, the numbers of those seen from it, itself first and the nearest before others

var _keys: Array = [] # Vector3i, in the cells' order
var _numbers := {} # Vector3i -> its place in _keys
var _solid: TriangleMesh
var _from: Array[PackedVector3Array] = []
var _to: Array[PackedVector3Array] = []


func _init(map: MapFaces) -> void:
	_keys = map.cells.keys()
	var corners := PackedVector3Array()
	for key: Vector3i in _keys:
		_numbers[key] = _numbers.size()
		var cell: MapFaces.Cell = map.cells[key]
		_from.append(_eyes_over(cell.walked))
		_to.append(_points_on(cell.drawn))
		for face in cell.drawn:
			if map.materials[face.material].transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				for i in range(1, face.points.size() - 1):
					corners.append_array([_near(face.points[0]), _near(face.points[i]), _near(face.points[i + 1])])
	_solid = TriangleMesh.new()
	if not corners.is_empty():
		_solid.create_from_faces(corners)
	seen.resize(_keys.size())
	var task := WorkerThreadPool.add_group_task(_look_from, _keys.size(), -1, true, "What is seen from where in the map")
	WorkerThreadPool.wait_for_group_task_completion(task)
	_solid = null


# (a thread of the pool's; each writes its own cell's place alone)
func _look_from(index: int) -> void:
	var here: Vector3i = _keys[index]
	var by_way := PackedInt64Array() # the nearest first: how far, then the number
	for other in _keys.size():
		by_way.append((_keys[other] - here).length_squared() << NUMBER_BITS | other)
	by_way.sort()
	# (a gap no ray found is mostly beside something that one did find)
	var beside_seen := {}
	var near_seen := {}
	var left := by_way
	var before := 0
	while left.size() != before: # (what is found may lie beside one passed over)
		before = left.size()
		var passed_over := PackedInt64Array()
		for packed in left:
			var other := packed & (1 << NUMBER_BITS) - 1
			var key: Vector3i = _keys[other]
			if not _is_beside(key, here) and not _may_be_seen(key, here, near_seen):
				passed_over.append(packed)
			elif _is_beside(key, here) or _sees(_from[index], _to[other]):
				for step in _around:
					beside_seen[key + step] = true
				for step in _near_by:
					near_seen[key + step] = true
		left = passed_over
	var out := PackedInt32Array()
	for packed in by_way:
		var other := packed & (1 << NUMBER_BITS) - 1
		if beside_seen.has(_keys[other]):
			out.append(other)
	seen[index] = out


# What is seen is seen through one of the cells before it on the way there: not when the map has all of those and nothing
# in or near them is seen. It spares the rays to most of a large map.
func _may_be_seen(key: Vector3i, from: Vector3i, near_seen: Dictionary) -> bool:
	var way := (from - key).sign()
	for step: Vector3i in _before:
		var before := key + step * way
		if before != key and (near_seen.has(before) or not _numbers.has(before)):
			return true
	return false


static func _is_beside(a: Vector3i, b: Vector3i) -> bool:
	return maxi(maxi(absi(a.x - b.x), absi(a.y - b.y)), absi(a.z - b.z)) <= 1


# Every step of `least` to `most` on each axis
static func _steps(least: int, most: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(least, most + 1):
		for y in range(least, most + 1):
			for z in range(least, most + 1):
				out.append(Vector3i(x, y, z))
	return out


func _sees(from: PackedVector3Array, to: PackedVector3Array) -> bool:
	for eye in from:
		for point in to:
			if _solid.intersect_segment(eye, point).is_empty():
				return true
	return false


static func _eyes_over(faces: Array[MapFaces.Face]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for face in faces:
		if face.flags & MapFaces.FLOOR != 0:
			for point in _inside(face):
				out.append(point - Vector3(0, EYES, 0))
	return _some(out)


static func _points_on(faces: Array[MapFaces.Face]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for face in faces:
		var off := MapFaces.normal_of(face) * CLEAR
		for point in _inside(face):
			out.append(point + off)
	return _some(out)


# The middle and points towards the corners
static func _inside(face: MapFaces.Face) -> PackedVector3Array:
	const TOWARDS := 0.9
	var middle := Vector3.ZERO
	for point in face.points:
		middle += point / face.points.size()
	var out := PackedVector3Array([_near(middle)])
	for point in face.points:
		out.append(_near(middle.lerp(point, TOWARDS)))
	return out


# (a file's middle is the origin here: small numbers are exact)
static func _near(point: Vector3) -> Vector3:
	return point - Vector3.ONE * MapFaces.MIDDLE


# MOST_POINTS of them, from everywhere in the list
static func _some(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() <= MOST_POINTS:
		return points
	var out := PackedVector3Array()
	for i in MOST_POINTS:
		out.append(points[i * points.size() / MOST_POINTS])
	return out
