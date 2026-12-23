## What the Inspector's side of a story needs to know of King's Field IV
@tool
extends "../../story/editing/story_kit.gd"

const ContentFiles := preload("../content/content_files.gd")
const CreatureFiles := preload("../content/creature_files.gd")
const Game := preload("../game.gd")
const MagicFiles := preload("../content/magic_files.gd")
const MapChanges := preload("../map_changes.gd")
const MapData := preload("../map_data.gd")
const ModFiles := preload("../mod_files.gd")
const OwnMapFiles := preload("../own/own_map_files.gd")
const Space := preload("../map_space.gd")
const Words := preload("../api/story_words.gd")
const GAME_ITEMS := 380


func words() -> GDScript:
	return Words


func class_of(part: String) -> String:
	return "HolylandStory" + part


func script_of(part: String) -> GDScript:
	return load("res://addons/verdot/holyland/story/%s.gd" % class_of(part).to_snake_case())


func place_to_godot(at: Array) -> Vector3:
	return Space.position_to_godot(at)


func place_to_game(at: Vector3) -> Array:
	return Space.position_to_game(at)


func heading_to_godot(heading: float) -> float:
	return -heading


func heading_to_game(degrees: float) -> float:
	return Space.heading_to_game(degrees)


func names(what: String) -> PackedStringArray:
	match what:
		Words.ITEM:
			return PackedStringArray(_own(ContentFiles.all(), ContentFiles.id_of) + _numbered(range(GAME_ITEMS), what))
		Words.MAP:
			return PackedStringArray(_numbered(OwnMapFiles.numbers(), what) + _numbered(_game_maps().keys(), what))
		Words.CREATURE:
			return PackedStringArray(_own(CreatureFiles.all(), CreatureFiles.id_of))
		Words.MAGIC:
			return PackedStringArray(_own(MagicFiles.all(), MagicFiles.id_of))
	return []


func title_of(number: int, what: String) -> String:
	match what:
		Words.ITEM:
			var data: MapData = MapData.of(MapData.FIRST_MAP) if MapData.is_exported(MapData.FIRST_MAP) else null
			return data.item_name(number) if data != null and number < GAME_ITEMS else ""
		Words.MAP:
			return OwnMapFiles.title_of(number) if OwnMapFiles.numbers().has(number) else _game_maps().get(number, "")
	return ""


func folder() -> String:
	return ModFiles.folder()


func read(path: String) -> Dictionary:
	return MapChanges.read(path)


func write(path: String, what: Dictionary) -> bool:
	return MapChanges.write(path, what)


func make_mod() -> bool:
	return FileAccess.file_exists(ModFiles.folder() + "/mod.json") or ModFiles.set_details({})


# The names of the mod's own of a kind; those that change one of the game's have none
static func _own(all: Array, id_of: Callable) -> Array:
	return all.filter(func(one: Resource) -> bool: return not one.changes_the_game_s).map(id_of)


func _numbered(numbers: Array, what: String) -> Array:
	return numbers.map(func(number: int) -> String: return line_of(number, title_of(number, what)))


# The game's maps' names by number
static func _game_maps() -> Dictionary:
	var out := {}
	for map: Dictionary in Game.maps(PackedStringArray()):
		out[int(map.map)] = str(map.title)
	return out
