## One part of a story in the Inspector: an event, a step, a condition, a choice, a shop or its goods. Its fields are those of
## api/story_words.gd, so a step the game learns of needs nothing here. In the mod's story.json it is a {...}.
@tool
extends Resource

const Words := preload("../api/story_words.gd")
const Space := preload("../space.gd")
const Names := preload("story_names.gd")

## What each list in a field holds (by class, which the Inspector offers to make)
const LISTS := {Words.STEPS_LIST: "ZeptarStoryStep", Words.CONDITIONS_LIST: "ZeptarStoryCondition",
		Words.CHOICES_LIST: "ZeptarStoryChoice", Words.GOODS_LIST: "ZeptarStoryGoods"}
const TITLE := 40 # letters, of what it is called in a list

var values := {} # field -> as the Inspector shows it, only where it is not left out
var others := {} # what the file has that story_words.gd does not know, kept


# ---- What each kind says of itself ----

## The field that says which of its kinds it is, "do" of a step; "" when there is only one
func _which() -> String:
	return ""


## Its kinds -> their fields
func _kinds() -> Dictionary:
	return {}


## Fields it has whatever its kind
func _always() -> Dictionary:
	return {}


# ---- The file's form ----

func take(given: Dictionary) -> void:
	values.clear()
	others = given.duplicate(true)
	if _which() != "" and _kinds().has(given.get(_which())):
		values[_which()] = given[_which()]
		others.erase(_which())
	for field: String in _fields():
		if given.has(field):
			values[field] = _shown(given[field], _fields()[field][0])
			others.erase(field)
	_name_it()


func to_json() -> Dictionary:
	var out := {}
	if _which() != "":
		out[_which()] = _kind()
	for field: String in _fields():
		var is_needed: bool = _fields()[field][1] is String and _fields()[field][1] == Words.REQUIRED
		if is_needed or values.has(field):
			var written: Variant = _written(_value(field), _fields()[field][0])
			if is_needed or typeof(written) != typeof(_fields()[field][1]) or written != _fields()[field][1]:
				out[field] = written
	return out.merged(others)


# ---- The Inspector ----

func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _which() != "":
		out.append({"name": _which(), "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "usage": PROPERTY_USAGE_DEFAULT,
				"hint_string": ",".join(_kinds().keys().map(func(kind: String) -> String: return "%s:%s" % [kind.capitalize(), kind]))})
	for field: String in _fields():
		out.append(_property(field, _fields()[field][0]))
	return out


func _get(property: StringName) -> Variant:
	if property == _which() and _which() != "":
		return _kind()
	return _value(property) if _fields().has(String(property)) else null


func _set(property: StringName, value: Variant) -> bool:
	var is_kind := property == _which() and _which() != ""
	if not is_kind and not _fields().has(String(property)):
		return false
	values[String(property)] = value
	_name_it()
	if is_kind:
		notify_property_list_changed()
	emit_changed()
	return true


func _property_can_revert(property: StringName) -> bool:
	return _fields().has(String(property))


func _property_get_revert(property: StringName) -> Variant:
	return _left_out(String(property)) if _fields().has(String(property)) else null


# ---- Inside ----

func _kind() -> String:
	return values.get(_which(), _kinds().keys()[0])


func _fields() -> Dictionary:
	var fields: Dictionary = _kinds()[_kind()] if _which() != "" else {}
	return fields.merged(_always())


func _value(field: String) -> Variant:
	return values[field] if values.has(field) else _left_out(field)


func _left_out(field: String) -> Variant:
	var what: String = _fields()[field][0]
	var otherwise: Variant = _fields()[field][1]
	if otherwise is String and otherwise == Words.REQUIRED:
		otherwise = {Words.NUMBER: 0, Words.HEADING: 0, Words.REAL: 0.0, Words.YES: false, Words.PLACE: [], Words.PLACES: []}.get(what, [] if LISTS.has(what) else "")
	return _shown(otherwise, what)


func _property(field: String, what: String) -> Dictionary:
	var out := {"name": field, "type": TYPE_STRING, "usage": PROPERTY_USAGE_DEFAULT}
	match what:
		Words.NUMBER: out.type = TYPE_INT
		Words.REAL: out.type = TYPE_FLOAT
		Words.YES: out.type = TYPE_BOOL
		Words.PLACE: out.merge({"type": TYPE_VECTOR3, "hint": PROPERTY_HINT_NONE, "hint_string": "suffix:m"})
		Words.PLACES: out.merge({"type": TYPE_PACKED_VECTOR3_ARRAY, "hint": PROPERTY_HINT_NONE})
		Words.DOES: out.merge(_one_of(Words.DEEDS))
		Words.FIGHTS: out.merge(_one_of(Words.FIGHTING))
		Words.HEADING: out.merge({"hint": PROPERTY_HINT_RANGE, "hint_string": "-180,180,0.1,degrees"})
		Words.WORDS: out.hint = PROPERTY_HINT_MULTILINE_TEXT
		_ when LISTS.has(what):
			out.type = TYPE_ARRAY
			out.hint = PROPERTY_HINT_TYPE_STRING
			out.hint_string = "%d/%d:%s" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, LISTS[what]]
		_:
			var names := Names.of(what)
			if not names.is_empty():
				out.merge({"hint": PROPERTY_HINT_ENUM_SUGGESTION, "hint_string": ",".join(names)})
	if what == Words.HEADING:
		out.type = TYPE_FLOAT
	return out


static func _one_of(all: Array[String]) -> Dictionary:
	return {"hint": PROPERTY_HINT_ENUM, "hint_string": ",".join(all.map(func(one: String) -> String: return "%s:%s" % [one.capitalize(), one]))}


# As the Inspector shows it: places in metres, headings in degrees, things by number and name, lists of parts
func _shown(given: Variant, what: String) -> Variant:
	match what:
		Words.PLACE:
			return Space.position_to_godot(given) if given is Array and given.size() == 3 else Vector3.ZERO
		Words.PLACES:
			return PackedVector3Array(given.map(Space.position_to_godot))
		Words.HEADING:
			return wrapf(float(given) * 360.0 / Space.TURN, -180.0, 180.0)
		Words.NUMBER:
			return int(given)
		Words.REAL:
			return float(given)
	if LISTS.has(what):
		return parts(given if given is Array else [], LISTS[what])
	return Names.shown(given, what) if Names.NAMED.has(what) else given


func _written(shown: Variant, what: String) -> Variant:
	match what:
		Words.PLACE:
			return Space.position_to_game(shown) if shown != Vector3.ZERO else []
		Words.PLACES:
			return Array(shown).map(Space.position_to_game)
		Words.HEADING:
			return posmod(roundi(shown * Space.TURN / 360.0), Space.TURN)
	if LISTS.has(what):
		return written(shown)
	return Names.written(shown) if Names.NAMED.has(what) else shown


## Parts of a class made from what the file has
static func parts(given: Array, kind: String) -> Array:
	var out := []
	for one: Variant in given:
		if one is Dictionary:
			out.append(load("res://addons/verdot/zeptar/story/%s.gd" % kind.to_snake_case()).new())
			out.back().take(one)
	return out


## (an empty place of a list, which the Inspector adds first, is nothing yet)
static func written(all: Array) -> Array:
	return all.filter(func(part: Resource) -> bool: return part != null).map(func(part: Resource) -> Dictionary: return part.to_json())


# What a list in the Inspector calls it: "Say: Good day."
func _name_it() -> void:
	var first := ""
	for field: String in _fields():
		var value: Variant = _value(field)
		if value is String and value != "":
			first = value
			break
	var kind := _kind().capitalize() if _which() != "" else ""
	resource_name = ": ".join([kind, first].filter(func(part: String) -> bool: return part != "")).left(TITLE)
