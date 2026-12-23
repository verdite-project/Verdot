## What the Inspector's side of a story needs to know of its game: its words, how it names, places and turns things, and its mod's
## files. Each game's story/kit.gd extends this.
@tool
extends RefCounted

const Kinds := preload("../story_words.gd")

## What may be a number or a name
const NAMED: Array[String] = [Kinds.ITEM, Kinds.AREA, Kinds.MAP, Kinds.CREATURE, Kinds.OBJECT, Kinds.MAGIC]


# ---- The game's own ----

## Its api/story_words.gd
func words() -> GDScript:
	return null


## A part's class, by the end of its name ("Step"), and its script
func class_of(_part: String) -> String:
	return ""


func script_of(_part: String) -> GDScript:
	return null


func place_to_godot(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])


func place_to_game(at: Vector3) -> Array:
	return [at.x, at.y, at.z]


## In degrees, as Godot turns
func heading_to_godot(heading: float) -> float:
	return heading


func heading_to_game(degrees: float) -> float:
	return degrees


## The names there are of a kind of field; [] when any may be typed
func names(_what: String) -> PackedStringArray:
	return []


## What the game calls one of its own, "" when it has no name
func title_of(_number: int, _what: String) -> String:
	return ""


## The mod's folder
func folder() -> String:
	return ""


func read(_path: String) -> Dictionary:
	return {}


func write(_path: String, _what: Dictionary) -> bool:
	return false


## Makes the mod when there is none yet
func make_mod() -> bool:
	return false


# ---- For all ----

const FILES := {Kinds.FILE: ["ogg", "wav"], Kinds.PICTURE: ["png"]} # the kinds of fields that are a file of the mod's


## What the Inspector offers for a kind of field
func offered(what: String) -> PackedStringArray:
	return _files_in(folder(), "", FILES[what]) if FILES.has(what) else names(what)


# The mod's sounds, as story.json names them: "sounds/bell.ogg"
static func _files_in(mod: String, within: String, kinds: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var at := mod.path_join(within)
	if not DirAccess.dir_exists_absolute(at):
		return out
	for file in DirAccess.get_files_at(at):
		if file.get_extension().to_lower() in kinds:
			out.append(within.path_join(file))
	for inner in DirAccess.get_directories_at(at):
		out.append_array(_files_in(mod, within.path_join(inner), kinds))
	return out


## "284 HERB" is the game's item 284, "moon_blade" the mod's own
func name_shown(given: Variant, what: String) -> String:
	if not given is String and given < 0: # (any)
		return ""
	return given if given is String else line_of(int(given), title_of(int(given), what))


## "284 HERB" -> 284
func name_written(text: String) -> Variant:
	var first := text.strip_edges().get_slice(" ", 0)
	return first.to_int() if first.is_valid_int() and first.to_int() >= 0 else text.strip_edges()


# (a comma would end the choice)
static func line_of(number: int, title: String) -> String:
	return ("%d %s" % [number, title.replace(",", "").strip_edges()]).strip_edges()


## Parts made from what the file has
func parts(given: Array, part: String) -> Array:
	var out := []
	for one: Variant in given:
		if one is Dictionary:
			out.append(script_of(part).new())
			out.back().take(one)
	return out


## (an empty place of a list, which the Inspector adds first, is nothing yet)
func written(all: Array) -> Array:
	return all.filter(func(part: Resource) -> bool: return part != null).map(func(part: Resource) -> Dictionary: return part.to_json())
