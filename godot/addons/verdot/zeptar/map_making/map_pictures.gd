## The pictures of a map's materials, and where they are on the PlayStation: four sheets of 256 by 256 pixels, 256 colours
## to a picture. Pictures are made smaller, all alike, until they fit.
@tool
extends RefCounted

const Colours := preload("../models/colours.gd")
const TextureSheet := preload("../models/texture_sheet.gd")
const SHEET := 256 # pixels
const SHEETS := 4
const SHEETS_AT := Vector2i(320, 0) # in the video memory, whose pixels are two of a picture's
const PALETTES_AT := 480            # the rows of its video memory a map of the disc's has its palettes in
const PALETTES := 14
const RUN := 0x8000 # bytes the game reads of the file at a time
const HEADER := 16  # bytes, of an image in the file
const SMALLER := 0.9 # a step
const LEAST_SIDE := 2

var shrunk := 1.0
var bytes := PackedByteArray() # the area's file of images

var _places: Array[Rect2i] = [] # by material; x goes on from sheet to sheet
var _palettes := PackedInt32Array() # by material


func _init(materials: Array[BaseMaterial3D]) -> void:
	var pictures: Array[Image] = []
	for material in materials:
		var picture := TextureSheet.picture_of(material)
		if picture.get_width() > SHEET or picture.get_height() > SHEET:
			var side := float(SHEET) / maxi(picture.get_width(), picture.get_height())
			picture.resize(maxi(1, roundi(picture.get_width() * side)), maxi(1, roundi(picture.get_height() * side)), Image.INTERPOLATE_LANCZOS)
		pictures.append(picture)
	while not _place(pictures):
		shrunk *= SMALLER
	var out := StreamPeerBuffer.new()
	var groups := _grouped(pictures)
	_palettes.resize(pictures.size())
	for number in groups.size():
		var words := PackedInt32Array()
		for i: int in groups[number]:
			if pictures[i].get_size() != _places[i].size:
				pictures[i].resize(_places[i].size.x, _places[i].size.y, Image.INTERPOLATE_LANCZOS)
			words.append_array(Colours.words_of(pictures[i]))
			_palettes[i] = number
		var colours := Colours.new(words)
		_put(out, Rect2i(0, PALETTES_AT + number, Colours.COUNT, 1), colours.palette)
		var at := 0
		for i: int in groups[number]:
			var place := _places[i]
			var pixels := colours.numbers.slice(at, at + place.get_area())
			at += place.get_area()
			_put(out, Rect2i(SHEETS_AT.x + place.position.x / 2, SHEETS_AT.y + place.position.y, place.size.x / 2, place.size.y), pixels)
	_fill_run(out, HEADER)
	for i in HEADER / 2:
		out.put_u16(0xFFFF) # (the last)
	bytes = out.data_array


## Where in its sheet a material's `uv` (0 to 1) is
func pixel_of(material: int, uv: Vector2) -> Vector2i:
	var place := _places[material]
	var pixel := Vector2i((uv * Vector2(place.size)).round()).clamp(Vector2i.ZERO, place.size - Vector2i.ONE)
	return Vector2i(place.position.x % SHEET, place.position.y) + pixel


## A face's two texture words
func palette_word(material: int) -> int:
	return (PALETTES_AT + _palettes[material]) << 6


func page_word(material: int) -> int:
	const COLOURS_256 := 0x80
	const PAGE := 64
	return COLOURS_256 | (SHEETS_AT.x + _places[material].position.x / SHEET * SHEET / 2) / PAGE


# In rows on the sheets, the tallest first. False when they do not fit at the size they have now.
func _place(pictures: Array[Image]) -> bool:
	_places.resize(pictures.size())
	var order := range(pictures.size())
	order.sort_custom(func(a: int, b: int) -> bool: return pictures[a].get_height() > pictures[b].get_height())
	var at := Vector2i.ZERO
	var row := 0
	var sheet := 0
	for i: int in order:
		var small := Vector2i((Vector2(pictures[i].get_size()) * shrunk).round()).max(Vector2i.ONE * LEAST_SIDE)
		small.x += small.x % 2 # (two pixels to one of the memory's)
		if at.x + small.x > SHEET:
			at = Vector2i(0, at.y + row)
			row = 0
		if at.y + small.y > SHEET:
			sheet += 1
			at = Vector2i.ZERO
			row = 0
		if sheet == SHEETS:
			return shrunk * SHEET < LEAST_SIDE # (more than there is room for at any size: the last lie over others)
		_places[i] = Rect2i(at + Vector2i(sheet * SHEET, 0), small)
		at.x += small.x
		row = maxi(row, small.y)
	return true


# Which pictures share a palette: one each while there are enough, else those most alike, few colours before many
static func _grouped(pictures: Array[Image]) -> Array:
	var groups := []
	for i in pictures.size():
		var used := {}
		for word in Colours.words_of(pictures[i]):
			used[word] = true
		var small: Image = pictures[i].duplicate()
		small.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		var mean := small.get_pixel(0, 0)
		groups.append({"pictures": [i], "colours": used.size(), "mean": Vector3(mean.r, mean.g, mean.b)})
	while groups.size() > PALETTES:
		var best := [INF, 0, 1]
		for a in groups.size():
			for b in range(a + 1, groups.size()):
				var together: int = groups[a].colours + groups[b].colours
				var loss: float = maxf(0.0, together - Colours.COUNT + 1) / Colours.COUNT + groups[a].mean.distance_to(groups[b].mean) * together / Colours.COUNT
				if loss < best[0]:
					best = [loss, a, b]
		var gone: Dictionary = groups.pop_at(best[2])
		groups[best[1]].pictures.append_array(gone.pictures)
		groups[best[1]].mean = groups[best[1]].mean.lerp(gone.mean, float(gone.colours) / (gone.colours + groups[best[1]].colours))
		groups[best[1]].colours += gone.colours
	return groups.map(func(group: Dictionary) -> Array: return group.pictures)


# An image of the file: its place twice, then its rows. What would lie across two runs begins with the next one.
static func _put(out: StreamPeerBuffer, place: Rect2i, pixels: PackedByteArray) -> void:
	_fill_run(out, HEADER)
	for i in 2:
		for word: int in [place.position.x, place.position.y, place.size.x, place.size.y]:
			out.put_u16(word)
	var row := place.size.x * 2
	for y in place.size.y:
		_fill_run(out, row)
		out.put_data(pixels.slice(y * row, (y + 1) * row))


static func _fill_run(out: StreamPeerBuffer, needed: int) -> void:
	if RUN - out.get_position() % RUN < needed:
		while out.get_position() % RUN != 0:
			out.put_u8(0)
