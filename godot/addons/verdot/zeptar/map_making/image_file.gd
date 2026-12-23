## A file of images as an area of the disc has it: each its place in the PlayStation's video memory, twice, then its rows.
@tool
extends RefCounted

const RUN := 0x8000 # bytes the game reads of the file at a time: it drops what lies across two of them
const HEADER := 16  # bytes, before an image

var _out := StreamPeerBuffer.new()


## `place`: in the video memory's pixels, two bytes each
func add(place: Rect2i, pixels: PackedByteArray) -> void:
	_fill_run(HEADER)
	for i in 2:
		for word: int in [place.position.x, place.position.y, place.size.x, place.size.y]:
			_out.put_u16(word)
	var row := place.size.x * 2
	for y in place.size.y:
		_fill_run(row)
		_out.put_data(pixels.slice(y * row, (y + 1) * row))


## The whole file. Nothing is to be added after it.
func finished() -> PackedByteArray:
	_fill_run(HEADER)
	for i in HEADER / 2:
		_out.put_u16(0xFFFF)
	return _out.data_array


func _fill_run(needed: int) -> void:
	if RUN - _out.get_position() % RUN < needed:
		while _out.get_position() % RUN != 0:
			_out.put_u8(0)
