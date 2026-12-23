## An effect of the mod's: what a magic looks like and how it flies, or what a script shows (game.show_effect). A new one, made like one
## of the game's, or a change to one of the game's. How it moves is the way of the one it is like; its look may be another's. One of
## the game's sets off others, as a fire ball's beginning does the ball, its tail and its burst: a new one has all of them as its own, and
## its tint and size are theirs too. A field left at -1, or empty, stays as it is. Kept as a .tres in the mod's effects/; Holyland reads content.json, made
## from these (effect_files.gd). There is room for 3072 in all mods, with what they set off.
@tool
class_name HolylandEffect
extends Resource

const KEYS := 4
const FOLLOWERS := 3

## The game's effect this one is like (param/sfx.prm, 0 to 1023). A magic's Like has one: the Effect in param/magic.prm
@export_range(0, 1023) var like := 0
## A change to the game's effect `like`, not a new one: only what is given here changes
@export var changes_the_game_s := false

@export_group("Look")
## Another of the game's effects whose model, pictures, sizes and colours it has; -1: those of the one it is like
@export_range(-1, 1023) var looks_like := -1
## Its colours are shades of this one. Wholly transparent: as they are
@export var tint := Color(1, 1, 1, 0)
@export_range(1, 5000, 1, "suffix:%") var size := 100
## Its colours over its life, instead: at its beginning, at two times in between and at its end; transparency too. Four, or none
@export var colours := PackedColorArray()
## When the two in between are
@export var colour_frames := PackedInt32Array()
## How long its sizes and colours take, 30 to a second
@export_range(-1, 9999) var frames := -1

@export_group("Flight")
@export_range(-1, 500, 0.1, "suffix:m/s") var speed := -1.0
## After so many frames it flies no further; 0: no limit
@export_range(-1, 9999) var flight_frames := -1

@export_group("How Many")
@export_range(-1, 64) var at_once := -1
## How often it is sent out, and with how many frames in between
@export_range(-1, 255) var times := -1
@export_range(-1, 255) var times_every_frames := -1
@export_range(-1, 255) var delay_frames := -1

@export_group("What Follows")
## Shown where it ends
@export var on_end: HolylandEffect
## Set off beside it, up to three in place of those of the one it is like
@export var then: Array[HolylandEffect] = []
## and how many frames after its beginning, one number for each
@export var then_frames := PackedInt32Array()
## Fields for what it sets off, by the game's number of it: {"1": {"speed": 20}}, with the names content.json has
@export var parts := {}

## content.json's other fields (port/content/param_fields.cpp): "gravity" (m/s a second), "rotation_spread" (three numbers, degrees), "place",
## "place_spread" (three, cm), "sound", "turn_rate", "ground_height", "spread_angle", "spin_rate"
@export var more := {}


## The fields content.json has for it; `name_of`: an effect -> its name there
func fields(name_of: Callable) -> Dictionary:
	var out := {}
	if not changes_the_game_s:
		out["like"] = like
	if looks_like >= 0:
		out["looks_like"] = looks_like
	if tint.a > 0.0:
		out["tint"] = "#" + tint.to_html(false)
	if size != 100:
		out["size"] = size
	if colours.size() == KEYS:
		out["colours"] = _bytes_of(colours)
	if colour_frames.size() == KEYS - 2:
		out["colour_frames"] = Array(colour_frames)
	for field: String in ["frames", "flight_frames", "at_once", "times", "times_every_frames", "delay_frames"]:
		if get(field) >= 0:
			out[field] = get(field)
	if speed >= 0.0:
		out["speed"] = speed
	if on_end != null:
		out["on_end"] = name_of.call(on_end)
	if not then.is_empty() and then.size() <= FOLLOWERS:
		out["then"] = range(FOLLOWERS).map(func(i: int) -> Variant:
			return name_of.call(then[i]) if i < then.size() and then[i] != null else null)
		out["then_frames"] = range(FOLLOWERS).map(func(i: int) -> int: return then_frames[i] if i < then_frames.size() else 0)
	if not parts.is_empty() and not changes_the_game_s:
		out["parts"] = parts
	out.merge(more)
	return out


# (the game's transparency is whole at 128)
static func _bytes_of(of: PackedColorArray) -> Array:
	var out := []
	for colour in of:
		out.append_array([colour.r8, colour.g8, colour.b8, roundi(colour.a * 128.0)])
	return out
