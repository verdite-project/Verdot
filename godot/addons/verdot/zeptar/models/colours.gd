## The colours pixels are drawn with, 256 unless fewer are asked for, the PlayStation's way: the first is see-through, the others are 15-bit. The box of
## colours that is widest for how much it is used is cut in two, until there are enough.
@tool
extends RefCounted

const COUNT := 256
const HOLE := -1

var numbers := PackedByteArray() # into the palette, one for each pixel
var palette := PackedByteArray() # 16-bit colours


## Pixels as words_of() gives them
func _init(words: PackedInt32Array, most := COUNT) -> void:
	var used := {} # colour -> how many pixels
	for word in words:
		if word != HOLE:
			used[word] = used.get(word, 0) + 1
	var boxes := [used.keys()]
	var worths := [_worth(boxes[0], used)]
	while boxes.size() < most - 1 and worths.max() > 0.0:
		var widest := worths.find(worths.max())
		boxes.append(_cut(boxes[widest], used))
		worths[widest] = _worth(boxes[widest], used)
		worths.append(_worth(boxes[-1], used))
	var number_of := {HOLE: 0}
	palette.resize(most * 2)
	for i in boxes.size():
		var sum := Vector3.ZERO
		var count := 0
		for word: int in boxes[i]:
			number_of[word] = i + 1
			sum += Vector3(word & 31, word >> 5 & 31, word >> 10) * used[word]
			count += used[word]
		if count > 0:
			var mean := Vector3i((sum / count).round())
			palette.encode_u16((i + 1) * 2, mean.x | mean.y << 5 | mean.z << 10 | 0x8000)
	for word in words:
		numbers.append(number_of[word])


## An RGBA8 picture's pixels in rows, 15 bits each; HOLE where it is more than half see-through
static func words_of(image: Image) -> PackedInt32Array:
	var bytes := image.get_data()
	var out := PackedInt32Array()
	out.resize(bytes.size() / 4)
	for i in out.size():
		out[i] = HOLE if bytes[i * 4 + 3] < 128 else bytes[i * 4] >> 3 | (bytes[i * 4 + 1] >> 3) << 5 | (bytes[i * 4 + 2] >> 3) << 10
	return out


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
