## Where an object that is a warp takes the player ("leads_to" of its record: Zeptar's docs/MODS.md), as the Inspector shows it:
## an area by name or number, a place in Godot's space and a heading in degrees.
@tool
extends RefCounted

const AreaData := preload("area_data.gd")
const ModFiles := preload("mod_files.gd")
const Space := preload("space.gd")
const WARPS: Array[int] = [237, 239] # the kinds of object: entered with the button, and by walking in
const AREA := &"leads_to_area"
const PLACE := &"leads_to_place" # (0, 0, 0): where one comes into an area of the mod's
const HEADING := &"leads_to_heading"
const ALL: Array[StringName] = [AREA, PLACE, HEADING]


static func properties(now: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"name": AREA, "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR,
			"hint": PROPERTY_HINT_ENUM_SUGGESTION, "hint_string": ",".join(_choices())}]
	if not now.is_empty(): # (as its params say)
		out.append({"name": PLACE, "type": TYPE_VECTOR3, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_NONE, "hint_string": "suffix:m"})
		out.append({"name": HEADING, "type": TYPE_FLOAT, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,270,90,degrees"})
	return out


static func shown(now: Dictionary, property: StringName) -> Variant:
	match property:
		AREA:
			return "" if now.is_empty() else now.area if now.area is String else _title(int(now.area))
		PLACE:
			return Space.position_to_godot(now.position) if now.has("position") else Vector3.ZERO
	return now.get("heading", 0) * 360.0 / Space.TURN


## The record's "leads_to" with one of them changed
static func changed(now: Dictionary, property: StringName, value: Variant) -> Dictionary:
	var out := now.duplicate()
	match property:
		AREA when value == "":
			return {}
		AREA:
			out["area"] = value.to_int() if value[0].is_valid_int() else value # ("17 Screeching Area")
		PLACE when value == Vector3.ZERO:
			out.erase("position")
		PLACE:
			out["position"] = Space.position_to_game(value)
		HEADING:
			out["heading"] = posmod(roundi(value * Space.TURN / 360.0), Space.TURN)
	return out


static func _choices() -> Array:
	return Array(ModFiles.own_areas()) + AreaData.areas().map(func(area: Dictionary) -> String: return _title(int(area.area)))


static func _title(area: int) -> String:
	for one: Dictionary in AreaData.areas():
		if int(one.area) == area:
			return "%d %s" % [area, String(one.title).capitalize().replace(",", " ")]
	return str(area)
