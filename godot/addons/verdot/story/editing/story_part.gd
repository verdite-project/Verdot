## One part of a story in the Inspector: an event, a step, a condition, a choice, a shop or its goods. Its fields are those of
## its game's api/story_words.gd, so a step the game learns of needs nothing here. In the mod's story.json it is a {...}.
@tool
extends Resource

const Kinds := preload("../story_words.gd")
const Kit := preload("story_kit.gd")

## What each list in a field holds: the end of its class's name
const LISTS := {Kinds.STEPS_LIST: "Step", Kinds.CONDITIONS_LIST: "Condition", Kinds.CHOICES_LIST: "Choice", Kinds.GOODS_LIST: "Goods",
		Kinds.STAGES_LIST: "Stage"}
const TITLE := 40 # letters, of what it is called in a list

var values := {} # field -> as the Inspector shows it, only where it is not left out
var others := {} # what the file has that story_words.gd does not know, kept


# ---- What each kind says of itself ----

## How its game has things
func _kit() -> Kit:
	return null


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
		var is_needed: bool = _fields()[field][1] is String and _fields()[field][1] == Kinds.REQUIRED
		if is_needed or values.has(field):
			var written: Variant = _written(_value(field), _fields()[field][0])
			if not is_needed and written is String and written == "" and _kit().NAMED.has(_fields()[field][0]):
				continue # (none chosen)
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
	if otherwise is String and otherwise == Kinds.REQUIRED:
		otherwise = {Kinds.NUMBER: 0, Kinds.HEADING: 0, Kinds.REAL: 0.0, Kinds.YES: false, Kinds.PLACE: [], Kinds.PLACES: [], Kinds.MAP: 0}.get(
				what, [] if LISTS.has(what) else _one_of(what)[0] if not _one_of(what).is_empty() else "")
	return _shown(otherwise, what)


func _property(field: String, what: String) -> Dictionary:
	var out := {"name": field, "type": TYPE_STRING, "usage": PROPERTY_USAGE_DEFAULT}
	match what:
		Kinds.NUMBER: out.type = TYPE_INT
		Kinds.REAL: out.type = TYPE_FLOAT
		Kinds.YES: out.type = TYPE_BOOL
		Kinds.PLACE: out.merge({"type": TYPE_VECTOR3, "hint": PROPERTY_HINT_NONE, "hint_string": "suffix:m"})
		Kinds.PLACES: out.merge({"type": TYPE_PACKED_VECTOR3_ARRAY, "hint": PROPERTY_HINT_NONE})
		_ when not _one_of(what).is_empty():
			out.merge({"hint": PROPERTY_HINT_ENUM, "hint_string": ",".join(_one_of(what).map(func(one: String) -> String:
					return "%s:%s" % [one.capitalize(), one]))})
		Kinds.HEADING: out.merge({"hint": PROPERTY_HINT_RANGE, "hint_string": "-180,180,0.1,degrees"})
		Kinds.WORDS: out.hint = PROPERTY_HINT_MULTILINE_TEXT
		_ when LISTS.has(what):
			out.type = TYPE_ARRAY
			out.hint = PROPERTY_HINT_TYPE_STRING
			out.hint_string = "%d/%d:%s" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, _kit().class_of(LISTS[what])]
		_:
			var names := _kit().offered(what)
			if not names.is_empty():
				out.merge({"hint": PROPERTY_HINT_ENUM_SUGGESTION, "hint_string": ",".join(names)})
	if what == Kinds.HEADING:
		out.type = TYPE_FLOAT
	return out


# The words a field of a kind can be, [] when it is not one of some
func _one_of(what: String) -> Array:
	return _kit().words().ONE_OF.get(what, [])


# As the Inspector shows it: places in metres, headings in degrees, things by number and name, lists of parts
func _shown(given: Variant, what: String) -> Variant:
	match what:
		Kinds.PLACE:
			return _kit().place_to_godot(given) if given is Array and given.size() == 3 else Vector3.ZERO
		Kinds.PLACES:
			return PackedVector3Array(given.map(_kit().place_to_godot))
		Kinds.HEADING:
			return _kit().heading_to_godot(given)
		Kinds.NUMBER:
			return int(given)
		Kinds.REAL:
			return float(given)
	if LISTS.has(what):
		return _kit().parts(given if given is Array else [], LISTS[what])
	return _kit().name_shown(given, what) if _kit().NAMED.has(what) else given


func _written(shown: Variant, what: String) -> Variant:
	match what:
		Kinds.PLACE:
			return _kit().place_to_game(shown) if shown != Vector3.ZERO else []
		Kinds.PLACES:
			return Array(shown).map(_kit().place_to_game)
		Kinds.HEADING:
			return _kit().heading_to_game(shown)
	if LISTS.has(what):
		return _kit().written(shown)
	return _kit().name_written(shown) if _kit().NAMED.has(what) else shown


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
