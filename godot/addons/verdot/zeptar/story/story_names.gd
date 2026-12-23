## The names of things the Inspector offers in a story, and how it shows them: "284 HERB" is the game's item 284, "moon_blade" the
## mod's own.
@tool
extends RefCounted

const AreaData := preload("../area_data.gd")
const ModFiles := preload("../mod_files.gd")
const SharedKinds := preload("../shared_kinds.gd")
const Words := preload("../api/story_words.gd")

## What may be a number or a name
const NAMED: Array[String] = [Words.ITEM, Words.AREA, Words.CREATURE, Words.OBJECT, Words.MAGIC]


## Those there are of a kind; [] when any may be typed
static func of(what: String) -> PackedStringArray:
	match what:
		Words.ITEM:
			return PackedStringArray(_items())
		Words.AREA:
			return PackedStringArray(Array(ModFiles.own_areas()) + AreaData.areas().map(func(area: Dictionary) -> String:
					return _line(int(area.area), String(area.title).capitalize())))
		Words.CREATURE:
			return PackedStringArray(SharedKinds.new_creatures().keys())
		Words.ATTRIBUTE:
			return PackedStringArray(ZeptarPlayer.Attribute.keys().map(func(name: String) -> String: return name.to_lower()))
	return []


static func shown(given: Variant, what: String) -> String:
	if given is String:
		return given
	var data := AreaData.of(AreaData.SHARED) if what == Words.ITEM else null
	return _line(int(given), SharedKinds.item_name(data, given)) if data != null and data.problem == "" else str(int(given))


## "284 HERB" -> 284
static func written(text: String) -> Variant:
	var first := text.strip_edges().get_slice(" ", 0)
	return first.to_int() if first.is_valid_int() and first.to_int() >= 0 else text.strip_edges()


static func _items() -> Array:
	var data := AreaData.of(AreaData.SHARED)
	if data.problem != "":
		return []
	return SharedKinds.named_items(data).map(func(item: Variant) -> String:
			return item if item is String else _line(item, SharedKinds.item_name(data, item)))


# (a comma would end the choice)
static func _line(number: int, name: String) -> String:
	return ("%d %s" % [number, name.replace(",", "").strip_edges()]).strip_edges()
