## Which of a map's cells are seen from each: rays from over a cell's floors to the faces of the others. What is seen
## from a cell without a floor is what is right around it: the game puts together what is seen from every cell a place
## belongs to.
@tool
extends RefCounted

const MapFaces := preload("map_faces.gd")
const EYES := 1600.0  # units over the floor
const CLEAR := 24.0   # how far a ray stays from the faces it begins and ends at
const MOST_POINTS := 10

var seen: Array[PackedInt32Array] = [] # by cell, the numbers of those seen from it, itself first and the nearest before others

var _keys: Array = [] # Vector3i, in the cells' order
var _solid: TriangleMesh
var _from: Array[PackedVector3Array] = []
var _to: Array[PackedVector3Array] = []


func _init(map: MapFaces) -> void:
	_keys = map.cells.keys()
	var corners := PackedVector3Array()
	for key: Vector3i in _keys:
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
	var direct := {}
	for other in _keys.size():
		if other == index or _is_beside(_keys[other], _keys[index]) or _sees(_from[index], _to[other]):
			direct[_keys[other]] = true
	# (a gap no ray found is mostly beside something that one did find)
	var out := []
	for other in _keys.size():
		for key: Vector3i in direct if not direct.has(_keys[other]) else [_keys[other]]:
			if _is_beside(key, _keys[other]):
				out.append(other)
				break
	var here: Vector3i = _keys[index]
	out.sort_custom(func(a: int, b: int) -> bool: return (_keys[a] - here).length_squared() < (_keys[b] - here).length_squared())
	seen[index] = PackedInt32Array(out)


static func _is_beside(a: Vector3i, b: Vector3i) -> bool:
	return maxi(maxi(absi(a.x - b.x), absi(a.y - b.y)), absi(a.z - b.z)) <= 1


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
