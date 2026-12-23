## An area's title picture, which the game adds to the scene's light as the player comes in: black shows nothing of it.
@tool
extends RefCounted

const Colours := preload("../models/colours.gd")
const ImageFile := preload("image_file.gd")
const SIDE := 256
const COLOURS := 16
const COLOURS_AT := Rect2i(560, 495, COLOURS, 1) # in the video memory
const PIXELS_AT := Rect2i(960, 256, SIDE / 4, SIDE)

var problem := ""
var notes := PackedStringArray()

var _bytes := PackedByteArray()


func _init(path: String) -> void:
	var picture := Image.new()
	if picture.load(ProjectSettings.globalize_path(path)) != OK:
		problem = "%s cannot be read as a picture." % path
		return
	if picture.get_width() != picture.get_height():
		notes.append("%s is made %d by %d: a title picture is square." % [path.get_file(), SIDE, SIDE])
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	var black := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	black.fill(Color.BLACK)
	black.blend_rect(picture, Rect2i(0, 0, SIDE, SIDE), Vector2i.ZERO)
	var colours := Colours.new(Colours.words_of(black), COLOURS)
	var pixels := PackedByteArray()
	for i in range(0, SIDE * SIDE, 2):
		pixels.append(colours.numbers[i] | colours.numbers[i + 1] << 4)
	var out := ImageFile.new()
	out.add(COLOURS_AT, colours.palette)
	out.add(PIXELS_AT, pixels)
	_bytes = out.finished()


func contents() -> Array:
	return [_bytes]
