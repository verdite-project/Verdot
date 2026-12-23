## A glTF file made into a map of Shadow Tower's: the four members of COM/FDAT.T an area has for one (Zeptar's
## docs/AREA_FILES.md has the format). It takes nothing from the disc.
##
## The map is cut into cells of 4.096 m; each is a block, drawn from a part. Cells that are alike, as they are or
## turned by quarters, share their part.
@tool
extends RefCounted

const MapFaces := preload("map_faces.gd")
const MapPictures := preload("map_pictures.gd")
const MapSight := preload("map_sight.gd")
const TextureSheet := preload("../models/texture_sheet.gd")
const CELL := MapFaces.CELL
const ORIGIN := Vector3(1, -1, -1) * MapFaces.MIDDLE / MapFaces.UNITS
const NONE := 0xFF

const MOST_BLOCKS := 512
const MOST_PARTS := 256
const MOST_DRAWN_BYTES := 0x80000  # (Zeptar's room for them, port/area_file/new_area.hpp)
const MOST_WALKED_BYTES := 0x20000
const MOST_WALKED_POINTS := 271 # round one place
const MOST_SEEN := 250          # blocks from one place

const MASK_WORDS := 16 # of 32 blocks
const AXIS_CELLS := 128
const POINT_BYTES := 8

var problem := ""                # why there is no map, "" when there is one
var notes := PackedStringArray() # what is not as in the file
var records: Array[Dictionary] = [] # the blocks, as an area's list of them has them
var blocks := PackedByteArray()  # area * 10 + 1
var drawn := PackedByteArray()   # + 4
var walked := PackedByteArray()  # + 5
var pictures := PackedByteArray() # + 6
var ground: TriangleMesh         # what is walked on, in Godot's space, where an area has it
var mesh: ArrayMesh              # what is drawn, about its own origin, which an area has at ORIGIN

static var _read := {} # path -> [when it was written, MapFile]

var _name := ""
var _map: MapFaces
var _pictures: MapPictures
var _cells: Array = [] # the blocks' cells: Vector3i
var _parts := {} # a cell's faces in the game's format: [drawn, walked] -> the part's number
var _walked_points := PackedInt32Array() # by block


## The map of a file as it is now: made again only when the file was written since
static func of(path: String) -> RefCounted:
	var stamp := FileAccess.get_modified_time(path)
	if not _read.has(path) or _read[path][0] != stamp:
		_read[path] = [stamp, new(path)]
	return _read[path][1]


## The members of COM/FDAT.T it is, in order
func contents() -> Array[PackedByteArray]:
	return [blocks, drawn, walked, pictures]


## A place to stand near the file's origin, in Godot's space where an area has the map
func floor_near_middle() -> Vector3:
	const HEAD_M := 1.7
	const ASIDE := Vector3(0.011, 0.0, 0.017) # (a ray can slip through where faces meet)
	var places := records.map(func(block: Dictionary) -> Vector3: return Vector3(block.position[0], block.position[1], block.position[2]) \
			* Vector3(1, -1, -1) / MapFaces.UNITS + Vector3.UP * HEAD_M + ASIDE)
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(ORIGIN) < b.distance_squared_to(ORIGIN))
	for place: Vector3 in places:
		var hit := ground.intersect_ray(place, Vector3.DOWN) if ground != null else {}
		if not hit.is_empty():
			return hit.position
	return ORIGIN


func _init(path: String) -> void:
	_name = path.get_file()
	_map = MapFaces.new(ProjectSettings.globalize_path(path))
	problem = _map.problem
	if problem != "":
		return
	mesh = _map.mesh
	_cells = _map.cells.keys()
	if _cells.size() > MOST_BLOCKS:
		problem = "%s takes up %d cells of 4.1 m; the game has room for %d. Make it smaller, or two areas of it." % [_name, _cells.size(), MOST_BLOCKS]
		return
	for cell: Vector3i in _cells:
		if cell[cell.min_axis_index()] < 2 or cell[cell.max_axis_index()] > AXIS_CELLS - 3:
			problem = "%s reaches further than the game's world: 250 m to each side of its origin." % _name
			return
	_pictures = MapPictures.new(_map.materials)
	if _pictures.shrunk < 1.0:
		notes.append("%s: its pictures are made %d%% of their size: the game has room for four of 256 by 256 pixels." % [_name, roundi(_pictures.shrunk * 100)])
	_make_blocks()
	if problem == "":
		_make_models()
	if problem == "":
		_make_masks()
	ground = _ground()
	pictures = _pictures.bytes
	_map = null


# ---- Blocks and parts ------------------------------------------------------------------------------------------------

func _make_blocks() -> void:
	for cell: Vector3i in _cells:
		var faces: MapFaces.Cell = _map.cells[cell]
		var part := []
		var turn := 0
		for quarters in 4:
			var turned := [_part_of(_turned_back(faces.drawn, cell, quarters), _drawn_faces), _part_of(_turned_back(faces.walked, cell, quarters), _walked_faces)]
			if quarters == 0 or _parts.has(turned):
				part = turned
				turn = quarters
			if _parts.has(turned):
				break
		_walked_points.append(part[1].points)
		records.append({"part": _parts.get_or_add(part, _parts.size()), "region": 0, "turn": turn, "draw_flags": 0, "heading_bias": [0, 0],
				"zone": NONE, "cell": [cell.x, cell.y, cell.z], "y_offset": 128, "position": [cell.x * CELL, cell.y * CELL, cell.z * CELL]})
	if _parts.size() > MOST_PARTS:
		problem = "%s has %d different cells of 4.1 m; the game has room for %d. Repeat pieces at steps of 4.096 m, or make the map smaller." % [_name, _parts.size(), MOST_PARTS]


# A cell's faces about its middle, as they are before the game turns them by so many quarters. Always in the same order and
# from the same corner, so that cells that are alike become the same.
static func _turned_back(faces: Array[MapFaces.Face], cell: Vector3i, quarters: int) -> Array[MapFaces.Face]:
	var ordered := []
	for face in faces:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in face.points.size():
			points.append(_back(face.points[i] - Vector3(cell) * CELL, quarters).round())
			normals.append(_back(face.normals[i], quarters))
		var first := 0
		for i in points.size():
			if points[i] < points[first]:
				first = i
		var out := MapFaces.Face.new()
		out.material = face.material
		out.flags = face.flags
		out.points = points.slice(first) + points.slice(0, first)
		out.normals = normals.slice(first) + normals.slice(0, first)
		out.uvs = face.uvs.slice(first) + face.uvs.slice(0, first)
		ordered.append([Array(out.points), out.material, Array(out.uvs), out])
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a.slice(0, 3) < b.slice(0, 3))
	var out: Array[MapFaces.Face] = []
	out.assign(ordered.map(func(one: Array) -> MapFaces.Face: return one[3]))
	return out


# (a quarter of the game's brings x to z and z to -x)
static func _back(vector: Vector3, quarters: int) -> Vector3:
	for i in quarters:
		vector = Vector3(vector.z, vector.y, -vector.x)
	return vector


# Faces as the game has them: {counts: of each kind, faces, points: how many, point_bytes, normals: how many, normal_bytes}
func _part_of(faces: Array[MapFaces.Face], write: Callable) -> Dictionary:
	var points := {} # the game's -> its number
	var normals := {}
	var kinds: Array[StreamPeerBuffer] = []
	var counts := []
	for i in 4:
		kinds.append(StreamPeerBuffer.new())
		counts.append(0)
	for face in faces:
		var corners := []
		for point in face.points:
			corners.append(int(points.get_or_add(Vector3i(point), points.size())) * POINT_BYTES)
		for corner_set in _in_fours(corners):
			write.call(face, corner_set, corners, kinds, counts, normals)
	var out := PackedByteArray()
	for kind in kinds:
		out.append_array(kind.data_array)
	return {"counts": counts, "faces": out, "points": points.size(), "point_bytes": _vectors(points), "normals": normals.size(), "normal_bytes": _vectors(normals)}


# A convex face's corners in fours, and a three when one is left over; without corners that came together in rounding
static func _in_fours(corners: Array) -> Array:
	var kept := []
	for i in corners.size():
		if not kept.any(func(other: int) -> bool: return corners[other] == corners[i]):
			kept.append(i)
	var out := []
	for i in range(1, kept.size() - 1, 2):
		out.append([kept[0], kept[i], kept[i + 1]] + ([kept[i + 2]] if i + 2 < kept.size() else []))
	return out


# (a face of four has its corners in the order 0, 1, 3, 2 in the game)
static func _order(corner_set: Array) -> Array:
	return corner_set if corner_set.size() == 3 else [corner_set[0], corner_set[1], corner_set[3], corner_set[2]]


# The kinds in the order they lie: three and four corners with one normal, then with one to a corner
func _drawn_faces(face: MapFaces.Face, corner_set: Array, corners: Array, kinds: Array[StreamPeerBuffer], counts: Array, normals: Dictionary) -> void:
	const SEE_THROUGH := 2 # (of the PS1's drawing command)
	var order := _order(corner_set)
	var turns := order.map(func(i: int) -> int: return _normal_at(normals, face.normals[i]))
	var smooth := turns.any(func(turn: int) -> bool: return turn != turns[0])
	var kind := (2 if smooth else 0) + order.size() - 3
	var out := kinds[kind]
	counts[kind] += 1
	var uvs := order.map(func(i: int) -> int:
			var pixel := _pictures.pixel_of(face.material, face.uvs[i])
			return pixel.x | pixel.y << 8)
	var mixed := TextureSheet.is_mixed(_map.materials[face.material])
	for word: int in [uvs[0], _pictures.palette_word(face.material), uvs[1], _pictures.page_word(face.material), uvs[2], (SEE_THROUGH if mixed else 0) << 8]:
		out.put_u16(word)
	if order.size() == 4:
		out.put_u16(uvs[3])
		out.put_u16(0)
	if smooth:
		for i in order.size():
			out.put_u16(turns[i])
			out.put_u16(corners[order[i]])
		return
	out.put_u16(turns[0])
	for i: int in order:
		out.put_u16(corners[i])
	if order.size() == 4:
		out.put_u16(0) # (28 bytes)


func _walked_faces(face: MapFaces.Face, corner_set: Array, corners: Array, kinds: Array[StreamPeerBuffer], counts: Array, normals: Dictionary) -> void:
	var order := _order(corner_set)
	var kind := order.size() - 3
	var out := kinds[kind]
	counts[kind] += 1
	out.put_u16(0) # (it pushes nobody)
	out.put_u16(face.flags)
	out.put_u16(_normal_at(normals, MapFaces.normal_of(face)))
	for i: int in order:
		out.put_u16(corners[i])
	if order.size() == 4:
		out.put_u16(0) # (16 bytes)


# Where in the part's normals it is, there now if it was not
static func _normal_at(normals: Dictionary, normal: Vector3) -> int:
	return int(normals.get_or_add(Vector3i((normal * 4096.0).round()), normals.size())) * POINT_BYTES


static func _vectors(from: Dictionary) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for vector: Vector3i in from:
		for value: int in [vector.x, vector.y, vector.z, 0]:
			out.put_16(value)
	return out.data_array


# ---- The two models --------------------------------------------------------------------------------------------------

func _make_models() -> void:
	drawn = _model(0)
	walked = _model(1)
	for model: Array in [[drawn, MOST_DRAWN_BYTES, "to be seen", "faces, or larger pictures that repeat less"], [walked, MOST_WALKED_BYTES, "to be walked on", "faces with \"-nocol\" in their nodes' names"]]:
		if model[0].size() > model[1]:
			problem = "%s takes %d KB %s; the game has room for %d. Give it fewer %s." % [_name, model[0].size() >> 10, model[2], model[1] >> 10, model[3]]


# The file's header, every part's, then each part's faces, points and normals. `which`: 0 what is drawn, 1 what is walked on
func _model(which: int) -> PackedByteArray:
	const PART_HEADER := 40
	var headers := StreamPeerBuffer.new()
	var data := PackedByteArray()
	for word: int in [65, 0, _parts.size()]:
		headers.put_u32(word)
	var data_at := _parts.size() * PART_HEADER
	for both: Array in _parts:
		var part: Dictionary = both[which]
		var faces_at := data_at + data.size()
		data.append_array(part.faces)
		var points_at := data_at + data.size()
		data.append_array(part.point_bytes)
		for word: int in [points_at, part.points, data_at + data.size(), part.normals, faces_at, 0]:
			headers.put_u32(word)
		data.append_array(part.normal_bytes)
		var c: Array = part.counts
		for count: int in ([c[0], c[2], c[1], c[3], 0, 0, 0, 0] if which == 0 else [0, 0, 0, 0, c[0], 0, c[1], 0]):
			headers.put_u16(count)
	var out := headers.data_array + data
	out.resize(out.size() + 4) # (room for the checksum)
	return out


# ---- Which blocks are where, and seen from where ---------------------------------------------------------------------

func _make_masks() -> void:
	var ranges := [] # by block, for each axis the first and last cell it is around
	for index in _cells.size():
		ranges.append(_range_of(index))
	var around := {} # Vector3i, a place's own cell -> the blocks that are walked on there
	for index in ranges.size():
		var r: Array = ranges[index]
		for x in range(r[0][0], r[0][1] + 1):
			for y in range(r[1][0], r[1][1] + 1):
				for z in range(r[2][0], r[2][1] + 1):
					around.get_or_add(Vector3i(x, y, z), []).append(index)
	_check_points(around)
	if problem != "":
		return
	var seen := MapSight.new(_map).seen
	_leave_out_far(seen, around)
	var out := StreamPeerBuffer.new()
	for index in MOST_BLOCKS:
		if index < records.size():
			var record := records[index]
			for value: int in [record.part, 0, 0, record.turn, 0, 0, 0, NONE] + record.cell + [record.y_offset]:
				out.put_u8(value)
		else:
			for value: int in [0, NONE, 0, 0, 0, 0, 0, NONE, NONE, 0, 0, 0]:
				out.put_u8(value)
	for index in MOST_BLOCKS:
		out.put_data(_mask(seen[index] if index < seen.size() else PackedInt32Array()))
	for axis in 3:
		var at_cell: Array[PackedInt32Array] = []
		at_cell.resize(AXIS_CELLS)
		for index in ranges.size():
			for cell in range(maxi(ranges[index][axis][0], 0), mini(ranges[index][axis][1], AXIS_CELLS - 1) + 1):
				at_cell[cell].append(index)
		for numbers in at_cell:
			out.put_data(_mask(numbers))
	out.put_u32(0) # (room for the checksum)
	blocks = out.data_array


static func _mask(numbers: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(MASK_WORDS * 4)
	for number in numbers:
		out[number >> 3] |= 1 << (number & 7)
	return out


# The cells (a place / 4096) in which the game has to know of a block: [[first, last]] for x, y and z
func _range_of(index: int) -> Array:
	const BESIDE := 600.0  # units: further than anyone's side reaches
	const OVER := 2048.0   # a floor is stood on by eyes this much over it
	const UNDER := 300.0   # a ceiling is met by eyes this much under it
	const HIGHEST := 12    # cells a fall may begin over a floor
	const EDGE := 1.0
	var key: Vector3i = _cells[index]
	var cell: MapFaces.Cell = _map.cells[key]
	var low := Vector3.INF
	var high := -Vector3.INF
	var has_floor := false
	for face: MapFaces.Face in cell.walked + cell.drawn:
		var is_floor := face.flags & MapFaces.FLOOR != 0
		has_floor = has_floor or is_floor
		for point in face.points:
			low = low.min(point - Vector3(BESIDE, OVER if is_floor else 0.0, BESIDE))
			high = high.max(point + Vector3(BESIDE, 0.0 if is_floor else UNDER, BESIDE))
	var out := []
	for axis in 3:
		out.append([floori((low[axis] + EDGE) / CELL), floori((high[axis] - EDGE) / CELL)])
	for axis: int in [0, 2]: # (a place's own cell and the next block's meet in it)
		out[axis] = [maxi(out[axis][0], key[axis] - 1), mini(out[axis][1], key[axis])]
	# over a floor nothing else is over, all the way up: who falls or looks from there is still in the map
	if has_floor:
		var top := key.y - 1
		while key.y - top < HIGHEST and top > 0 and not _map.cells.has(Vector3i(key.x, top, key.z)):
			top -= 1
		out[1][0] = mini(out[1][0], top)
	return out


# The game puts the points of all that is round a place in one list, also while a step leads into the next cell
func _check_points(around: Dictionary) -> void:
	for cell: Vector3i in around:
		for step in [Vector3i.ZERO, Vector3i.RIGHT, Vector3i.UP, Vector3i.BACK]:
			var together := {}
			for index: int in around[cell] + around.get(cell + step, []):
				together[index] = _walked_points[index]
			var count: int = together.values().reduce(func(sum: int, points: int) -> int: return sum + points, 0)
			if count > MOST_WALKED_POINTS:
				var at := (Vector3(cell) + Vector3.ONE * 0.5) * CELL - Vector3.ONE * MapFaces.MIDDLE
				problem = "%s has %d points to walk on around (%.0f, %.0f, %.0f); the game has room for %d. Give the details \"-nocol\" in their nodes' names, and plain shapes with \"-colonly\" in their place." % [
						_name, count, at.x / MapFaces.UNITS, -at.y / MapFaces.UNITS, -at.z / MapFaces.UNITS, MOST_WALKED_POINTS]
				return


# (the game has room for 256 blocks to be seen at a time)
func _leave_out_far(seen: Array[PackedInt32Array], around: Dictionary) -> void:
	var left_out := false
	for cell: Vector3i in around:
		var together := {}
		for index: int in around[cell]:
			for other in seen[index]:
				together[other] = true
		if together.size() <= MOST_SEEN:
			continue
		left_out = true
		var by_way := together.keys()
		by_way.sort_custom(func(a: int, b: int) -> bool: return (_cells[a] - cell).length_squared() < (_cells[b] - cell).length_squared())
		var kept := {}
		for other: int in by_way.slice(0, MOST_SEEN):
			kept[other] = true
		for index: int in around[cell]:
			seen[index] = PackedInt32Array(Array(seen[index]).filter(func(other: int) -> bool: return kept.has(other)))
	if left_out:
		notes.append("%s: more is in view at some places than the game can show (%d cells of 4.1 m); the furthest is left out there." % [_name, MOST_SEEN])


func _ground() -> TriangleMesh:
	var corners := PackedVector3Array()
	for cell: Vector3i in _map.cells:
		for face: MapFaces.Face in _map.cells[cell].walked:
			for i in range(1, face.points.size() - 1):
				for point in [face.points[0], face.points[i], face.points[i + 1]]:
					corners.append(point * Vector3(1, -1, -1) / MapFaces.UNITS)
	if corners.is_empty():
		return null
	var out := TriangleMesh.new()
	out.create_from_faces(corners)
	return out
