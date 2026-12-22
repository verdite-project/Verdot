## An item's pictures in the menus, in the game's own form, made from one picture file: what it shows is cut out and fitted
## into each of the sizes the menus have. What is see-through in the file is so in the game.
@tool
extends RefCounted

## A size's place in COM/ICON.T, counted from the item's icon number -> its pixels
const SIZES := {0: Vector2i(56, 28), 200: Vector2i(292, 124), 400: Vector2i(24, 24), 600: Vector2i(128, 128)}
const MARGIN := 1       # pixels left free around it
const SEE_THROUGH := 0.5 # less than this is not drawn

var problem := ""
var notes := PackedStringArray()
var pictures := {} ## a key of SIZES -> the file's bytes


## In the order of SIZES
func contents() -> Array:
	return pictures.values()


func _init(path: String) -> void:
	var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if image == null or image.is_empty():
		problem = "%s: this picture cannot be read." % path
		return
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var shown := image.get_used_rect()
	if shown.size == Vector2i.ZERO:
		problem = "%s: the whole picture is see-through." % path
		return
	image = image.get_region(shown)
	for place: int in SIZES:
		pictures[place] = _picture_file(_fitted(image, SIZES[place]))


static func _fitted(image: Image, size: Vector2i) -> Image:
	var room := Vector2(size - Vector2i.ONE * MARGIN * 2)
	var scale := minf(room.x / image.get_width(), room.y / image.get_height())
	var small := image.duplicate() as Image
	small.resize(maxi(1, int(image.get_width() * scale)), maxi(1, int(image.get_height() * scale)),
			Image.INTERPOLATE_LANCZOS if scale < 1.0 else Image.INTERPOLATE_NEAREST)
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), (size - small.get_size()) / 2)
	return out


# The PlayStation's picture file, 16-bit colours; it says it lies at (0, 0), and each menu puts it where it wants it
static func _picture_file(image: Image) -> PackedByteArray:
	const MARK := 0x10
	const COLOURS_16_BIT := 2
	const BLOCK_HEADER := 12
	const NEARLY_BLACK := 0x0421 # (0 is see-through)
	var out := StreamPeerBuffer.new()
	out.put_u32(MARK)
	out.put_u32(COLOURS_16_BIT)
	out.put_u32(BLOCK_HEADER + image.get_width() * image.get_height() * 2)
	for word: int in [0, 0, image.get_width(), image.get_height()]:
		out.put_u16(word)
	for y in image.get_height():
		for x in image.get_width():
			var colour := image.get_pixel(x, y)
			var word := colour.r8 >> 3 | (colour.g8 >> 3) << 5 | (colour.b8 >> 3) << 10
			out.put_u16(0 if colour.a < SEE_THROUGH else word if word != 0 else NEARLY_BLACK)
	return out.data_array
