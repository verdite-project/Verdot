## The page in the game's creature book of a kind of creature the mod adds ("book" of it: Zeptar's docs/MODS.md), as the Inspector
## shows it. What the page does not say is as the page of the kind it is a copy of has it.
@tool
extends RefCounted

const HAS := &"in_creature_book"
const TEXT := &"book_text"
const TYPE := &"book_type"
const ABILITIES := &"book_abilities"
const TYPES: Array[String] = ["demon king", "demon", "bug", "gel", "plant", "battle demon", "earth elemental", "fire elemental", "undead",
		"water elemental", "beast", "shadow", "high demon", "unknown"]
const ABILITY_NAMES: Array[String] = ["laugh", "scream", "hurl rock", "mp drain", "warp", "curse", "darkness", "drain"]
const MOST_ABILITIES := 3
## Numbers, by how they are called in the file -> the most of each
const FIGURES := {"hp": 9999, "soul_points": 99, "height_mm": 32767, "weight_kg": 3276, "weapon_attack": 999, "magic_attack": 999,
		"weapon_defense": 999, "magic_defense": 999}
const AS_ITS_LIKE := -1


static func properties(has_page: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"name": HAS, "type": TYPE_BOOL, "usage": PROPERTY_USAGE_EDITOR}]
	if not has_page:
		return out
	out.append({"name": TEXT, "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_MULTILINE_TEXT})
	out.append({"name": TYPE, "type": TYPE_STRING, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_ENUM_SUGGESTION, "hint_string": ",".join(TYPES)})
	for figure: String in FIGURES:
		out.append({"name": "book_" + figure, "type": TYPE_FLOAT if figure == "weight_kg" else TYPE_INT, "usage": PROPERTY_USAGE_EDITOR,
				"hint": PROPERTY_HINT_RANGE, "hint_string": "%d,%d,%s" % [AS_ITS_LIKE, FIGURES[figure], "0.1" if figure == "weight_kg" else "1"]})
	out.append({"name": ABILITIES, "type": TYPE_INT, "usage": PROPERTY_USAGE_EDITOR, "hint": PROPERTY_HINT_FLAGS, "hint_string": ",".join(ABILITY_NAMES)})
	return out


static func is_one(property: StringName) -> bool:
	return property in [HAS, TEXT, TYPE, ABILITIES] or (property.begins_with("book_") and FIGURES.has(_figure(property)))


## `now`: the record's "book"
static func shown(now: Dictionary, property: StringName) -> Variant:
	match property:
		TEXT:
			return now.get("text", "")
		TYPE:
			return now.get("type", "")
		ABILITIES:
			return now.get("abilities", []).reduce(func(bits: int, one: String) -> int: return bits | 1 << maxi(ABILITY_NAMES.find(one), 0), 0)
	return now.get(_figure(property), AS_ITS_LIKE)


## The record's "book" with one of them changed
static func changed(now: Dictionary, property: StringName, value: Variant) -> Dictionary:
	var out := now.duplicate()
	var field := {TEXT: "text", TYPE: "type", ABILITIES: "abilities"}.get(property, _figure(property)) as String
	if property == ABILITIES:
		value = ABILITY_NAMES.filter(func(one: String) -> bool: return int(value) & 1 << ABILITY_NAMES.find(one)).slice(0, MOST_ABILITIES)
	if value is String and value == "" or value is Array and value.is_empty() or FIGURES.has(field) and value < 0:
		out.erase(field)
	else:
		out[field] = value
	return out


static func _figure(property: StringName) -> String:
	return String(property).trim_prefix("book_")
