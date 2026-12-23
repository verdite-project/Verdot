## What the Inspector's side of a story needs to know of Shadow Tower
@tool
extends "../../story/editing/story_kit.gd"

const AreaChanges := preload("../area_changes.gd")
const AreaData := preload("../area_data.gd")
const ModFiles := preload("../mod_files.gd")
const SharedKinds := preload("../shared_kinds.gd")
const Space := preload("../space.gd")
const Words := preload("../api/story_words.gd")


func words() -> GDScript:
	return Words


func class_of(part: String) -> String:
	return "ZeptarStory" + part


func script_of(part: String) -> GDScript:
	return load("res://addons/verdot/zeptar/story/%s.gd" % class_of(part).to_snake_case())


func place_to_godot(at: Array) -> Vector3:
	return Space.position_to_godot(at)


func place_to_game(at: Vector3) -> Array:
	return Space.position_to_game(at)


func heading_to_godot(heading: float) -> float:
	return wrapf(heading * 360.0 / Space.TURN, -180.0, 180.0)


func heading_to_game(degrees: float) -> float:
	return posmod(roundi(degrees * Space.TURN / 360.0), Space.TURN)


func names(what: String) -> PackedStringArray:
	match what:
		Words.ITEM:
			return PackedStringArray(_items())
		Words.AREA:
			return PackedStringArray(Array(ModFiles.own_areas()) + AreaData.areas().map(func(area: Dictionary) -> String:
					return line_of(int(area.area), String(area.title).capitalize())))
		Words.CREATURE:
			return PackedStringArray(SharedKinds.new_creatures().keys())
		Words.ATTRIBUTE:
			return PackedStringArray(ZeptarPlayer.Attribute.keys().map(func(name: String) -> String: return name.to_lower()))
	return []


func title_of(number: int, what: String) -> String:
	var data := AreaData.of(AreaData.SHARED) if what == Words.ITEM else null
	return SharedKinds.item_name(data, number) if data != null and data.problem == "" else ""


func folder() -> String:
	return ModFiles.folder()


func read(path: String) -> Dictionary:
	return AreaChanges.read(path)


func write(path: String, what: Dictionary) -> bool:
	return AreaChanges.write_as_it_is(path, what)


func make_mod() -> bool:
	return ModFiles.exists() or ModFiles.set_details({})


func _items() -> Array:
	var data := AreaData.of(AreaData.SHARED)
	if data.problem != "":
		return []
	return SharedKinds.named_items(data).map(func(item: Variant) -> String:
			return item if item is String else line_of(item, SharedKinds.item_name(data, item)))
