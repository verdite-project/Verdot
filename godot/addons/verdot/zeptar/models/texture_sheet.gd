## The pictures of a model's materials on one sheet of 256 colours, the PlayStation's way: the first colour is
## see-through. Pictures are made smaller, all alike, until they fit.
extends RefCounted

const COLOURS := 256
const LEAST_SIDE := 4 # pixels
const SMALLER := 0.84 # a step

var size := Vector2i.ZERO
var pixels := PackedByteArray()  # numbers into the palette, `size` of them
var palette := PackedByteArray() # COLOURS 16-bit colours, as the PlayStation has them
var shrunk := 1.0                # how much smaller the pictures are than in the file

var _boxes: Array[Rect2i] = [] # by material


func _init(materials: Array[BaseMaterial3D], sheet: Vector2i) -> void:
	size = sheet
	var pictures: Array[Image] = []
	for material in materials:
		pictures.append(_picture_of(material))
	while not _place(pictures):
		shrunk *= SMALLER
	var whole := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for i in pictures.size():
		var small := pictures[i]
		if small.get_size() != _boxes[i].size:
			small.resize(_boxes[i].size.x, _boxes[i].size.y, Image.INTERPOLATE_LANCZOS)
		whole.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), _boxes[i].position)
	_to_colours(whole)


## Where on the sheet, in pixels, a material's `uv` (0 to 1) is
func pixel_of(material: int, uv: Vector2) -> Vector2i:
	var box := _boxes[material]
	return box.position + Vector2i((uv * Vector2(box.size)).floor()).clamp(Vector2i.ZERO, box.size - Vector2i.ONE)


static func _picture_of(material: BaseMaterial3D) -> Image:
	var image: Image = material.albedo_texture.get_image() if material.albedo_texture != null else null
	if image == null or image.is_empty():
		image = Image.create_empty(LEAST_SIDE, LEAST_SIDE, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if material.albedo_color != Color.WHITE:
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, image.get_pixel(x, y) * material.albedo_color)
	return image


# In rows, the tallest first. False when they do not fit at the size they have now.
func _place(pictures: Array[Image]) -> bool:
	_boxes.resize(pictures.size())
	var order := range(pictures.size())
	var side := func(length: int) -> int: return maxi(LEAST_SIDE, roundi(length * shrunk))
	order.sort_custom(func(a: int, b: int) -> bool: return pictures[a].get_height() > pictures[b].get_height())
	var at := Vector2i.ZERO
	var row := 0
	for i: int in order:
		var box := Vector2i(side.call(pictures[i].get_width()), side.call(pictures[i].get_height()))
		if at.x + box.x > size.x:
			at = Vector2i(0, at.y + row)
			row = 0
		if box.x > size.x or at.y + box.y > size.y:
			return shrunk * 4096 < LEAST_SIDE # (more pictures than there is room for, at any size: they lie over each other)
		_boxes[i] = Rect2i(at, box)
		at.x += box.x
		row = maxi(row, box.y)
	return true


# ---- 256 colours: the box of colours that is widest for how much it is used is cut in two, until there are enough ----

func _to_colours(image: Image) -> void:
	var used := {} # 15-bit colour -> how many pixels
	var words := PackedInt32Array()
	for y in size.y:
		for x in size.x:
			var c := image.get_pixel(x, y)
			var word := -1 if c.a < 0.5 else (int(c.r8) >> 3) | (int(c.g8) >> 3) << 5 | (int(c.b8) >> 3) << 10
			words.append(word)
			if word >= 0:
				used[word] = used.get(word, 0) + 1
	var numbers := {-1: 0}
	palette.resize(COLOURS * 2)
	var boxes := [used.keys()]
	var worths := [_worth(boxes[0], used)]
	while boxes.size() < COLOURS - 1 and worths.max() > 0.0:
		var widest := worths.find(worths.max())
		boxes.append(_cut(boxes[widest], used))
		worths[widest] = _worth(boxes[widest], used)
		worths.append(_worth(boxes[-1], used))
	for i in boxes.size():
		var sum := Vector3.ZERO
		var count := 0
		for word: int in boxes[i]:
			numbers[word] = i + 1
			sum += Vector3(word & 31, word >> 5 & 31, word >> 10) * used[word]
			count += used[word]
		if count > 0:
			var mean := Vector3i((sum / count).round())
			palette.encode_u16((i + 1) * 2, mean.x | mean.y << 5 | mean.z << 10 | 0x8000)
	for word in words:
		pixels.append(numbers[word])


static func _widths(words: Array) -> Vector3i:
	var low := Vector3i.ONE * 31
	var high := Vector3i.ZERO
	for word: int in words:
		var c := Vector3i(word & 31, word >> 5 & 31, word >> 10)
		low = low.min(c)
		high = high.max(c)
	return high - low


# How much cutting it helps; 0 for a box that is one colour
static func _worth(words: Array, used: Dictionary) -> float:
	if words.size() < 2:
		return 0.0
	var count := 0
	for word: int in words:
		count += used[word]
	var width := _widths(words)
	return width[width.max_axis_index()] * sqrt(count)


# Takes the upper half of the colours (by pixels) out of `words` along its widest side
static func _cut(words: Array, used: Dictionary) -> Array:
	var shift := _widths(words).max_axis_index() * 5
	words.sort_custom(func(a: int, b: int) -> bool: return (a >> shift & 31) < (b >> shift & 31))
	var half := 0
	for word: int in words:
		half += used[word]
	half /= 2
	var at := 0
	while at < words.size() - 1 and half > 0:
		half -= used[words[at]]
		at += 1
	at = clampi(at, 1, words.size() - 1)
	var upper := words.slice(at)
	words.resize(at)
	return upper
