## The pictures of a model's materials on one sheet of 256 colours, the PlayStation's way: the first colour is
## see-through. Pictures are made smaller, all alike, until they fit.
@tool
extends RefCounted

const Colours := preload("colours.gd")
const COLOURS := Colours.COUNT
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
		pictures.append(picture_of(material))
	while not _place(pictures):
		shrunk *= SMALLER
	var whole := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for i in pictures.size():
		var small := pictures[i]
		if small.get_size() != _boxes[i].size:
			small.resize(_boxes[i].size.x, _boxes[i].size.y, Image.INTERPOLATE_LANCZOS)
		whole.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), _boxes[i].position)
	var colours := Colours.new(Colours.words_of(whole))
	pixels = colours.numbers
	palette = colours.palette


## Where on the sheet, in pixels, a material's `uv` (0 to 1) is
func pixel_of(material: int, uv: Vector2) -> Vector2i:
	var box := _boxes[material]
	return box.position + Vector2i((uv * Vector2(box.size)).floor()).clamp(Vector2i.ZERO, box.size - Vector2i.ONE)


## An RGBA8 copy of its picture with its colour; a small one of the colour alone when it has none
static func picture_of(material: BaseMaterial3D) -> Image:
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
	if is_mixed(material):
		_without_haze(image)
	return image


## Whether what is behind it shows through (glTF's "BLEND", which Godot reads as the second)
static func is_mixed(material: BaseMaterial3D) -> bool:
	return material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]


# A face that lets things show through does so everywhere alike; only what is hardly there at all is a hole
static func _without_haze(image: Image) -> void:
	const HOLE := 0.1
	for y in image.get_height():
		for x in image.get_width():
			var colour := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(colour, 0.0 if colour.a < HOLE else 1.0))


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
