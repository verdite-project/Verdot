## A mod's story.json, read and checked by the tables of a game's api/story_words.gd: every field is there afterwards, and is what
## the table says. What is wrong is left out and said.
extends RefCounted

const Kinds := preload("story_words.gd")
const DEEPEST := 32 # steps within steps

var events: Array[Dictionary] = []
var lists := {} ## name -> steps, for "run"
var shops := {} ## name -> shop
var people: Array = []
var music: Array = []
var quests := {} ## name -> quest
var problems := PackedStringArray()

var _words: GDScript # the game's
var _depth := 0


static func of(text: String, words: GDScript) -> RefCounted:
	var file := new()
	file._words = words
	file._read(text)
	return file


func _read(text: String) -> void:
	var json := JSON.new()
	if json.parse(text) != OK:
		problems.append("it is not JSON: line %d: %s" % [json.get_error_line() + 1, json.get_error_message()])
		return
	if not json.data is Dictionary or json.data.get("format") != 1:
		problems.append("it must be {\"format\": 1, ...}")
		return
	var all: Dictionary = json.data
	for key: String in all:
		if key not in ["format", "events", "steps", "shops", "people", "quests", "music"]:
			problems.append("\"%s\" is not known" % key)
	for given: Variant in _array(all.get("events", []), "events"):
		var event := _event(given, "events[%d]" % events.size())
		events.append(event) # (also one that is left out, {}: "once" goes by the place)
	for name: String in _dictionary(all.get("steps", {}), "steps"):
		lists[name] = _steps(all.steps[name], "steps.%s" % name)
	for name: String in _dictionary(all.get("shops", {}), "shops"):
		shops[name] = _fields(all.shops[name], _words.SHOP, "shops.%s" % name)
		if shops[name].is_empty():
			shops.erase(name)
	for name: String in _dictionary(all.get("quests", {}), "quests"):
		var quest := _fields(all.quests[name], Kinds.QUEST, "quests.%s" % name)
		if not quest.is_empty():
			quests[name] = quest
	music = _records(all.get("music", []), _words.MUSIC, "music")
	people = _records(all.get("people", []), _words.PERSON, "people")
	for i in events.size():
		_check_names(events[i].get("do", []), "events[%d]" % i)
	for name: String in lists:
		_check_names(lists[name], "steps.%s" % name)


func _event(given: Variant, where: String) -> Dictionary:
	if not given is Dictionary or not _words.EVENTS.has(given.get("when")):
		problems.append("%s: \"when\" must be one of %s" % [where, ", ".join(_words.EVENTS.keys())])
		return {}
	var out := _fields(given, _words.EVENTS[given.when].fields.merged(_words.EVERY_EVENT), where, ["when", "id"])
	if not out.is_empty():
		out.when = given.when
		out.id = str(given.get("id", ""))
	return out


func _steps(given: Variant, where: String) -> Array:
	return _chosen(given, "do", Kinds.steps_of(_words), where, [])


func _conditions(given: Variant, where: String) -> Array:
	return _chosen(given, "is", _words.CONDITIONS, where, ["not"])


# A list of steps or conditions: each says by `key` which of `table` it is
func _chosen(given: Variant, key: String, table: Dictionary, where: String, others: Array) -> Array:
	var out := []
	_depth += 1
	if _depth > DEEPEST:
		problems.append("%s: too many steps within steps" % where)
		_depth -= 1
		return out
	var number := 0
	for one: Variant in _array(given, where):
		var here := "%s[%d]" % [where, number]
		number += 1
		if not one is Dictionary or not table.has(one.get(key)):
			problems.append("%s: \"%s\" must be one of %s" % [here, key, ", ".join(table.keys())])
			continue
		var fields: Dictionary = table[one[key]]
		var read := _fields(one, fields, "%s (%s)" % [here, one[key]], [key] + others)
		if read.is_empty() and not fields.is_empty():
			continue
		read[key] = one[key]
		for other: String in others:
			read[other] = one.get(other) == true
		out.append(read)
	_depth -= 1
	return out


# Each field of the table, as it says; {} when one that is required is missing or wrong
func _fields(given: Variant, table: Dictionary, where: String, others: Array = []) -> Dictionary:
	if not given is Dictionary:
		problems.append("%s must be {...}" % where)
		return {}
	for key: String in given:
		if not table.has(key) and not key in others:
			problems.append("%s: \"%s\" is not known" % [where, key])
	var out := {}
	for key: String in table:
		var needed: bool = table[key][1] is String and table[key][1] == Kinds.REQUIRED
		if not given.has(key) and needed:
			problems.append("%s: \"%s\" is missing" % [where, key])
			return {}
		var value: Variant = _value(given[key], table[key][0], "%s.%s" % [where, key]) if given.has(key) else table[key][1]
		if value == null and needed:
			return {}
		out[key] = value if value != null else table[key][1]
	return out


# What a field holds, null (and said) when it is not what it should be
func _value(given: Variant, what: String, where: String) -> Variant:
	match what:
		Kinds.STEPS_LIST:
			return _steps(given, where)
		Kinds.CONDITIONS_LIST:
			return _conditions(given, where)
		Kinds.CHOICES_LIST:
			return _records(given, Kinds.CHOICE, where)
		Kinds.STAGES_LIST:
			return _records(given, Kinds.STAGE, where)
		Kinds.GOODS_LIST:
			return _records(given, Kinds.GOODS, where)
	var good: Variant = _simple(given, what)
	if good == null:
		problems.append("%s: it should be: %s" % [where, what])
	return good


func _simple(given: Variant, what: String) -> Variant:
	if _words.ONE_OF.has(what):
		return given if given in _words.ONE_OF[what] else null
	var is_number := (given is float or given is int) and is_finite(given)
	match what:
		Kinds.TEXT, Kinds.WORDS, Kinds.NAME, Kinds.ATTRIBUTE:
			return given if given is String else null
		Kinds.FILE:
			return given if given is String and (given == "" or given.get_extension().to_lower() in ["ogg", "wav"]) else null
		Kinds.PICTURE:
			return given if given is String and (given == "" or given.get_extension().to_lower() == "png") else null
		Kinds.NUMBER:
			return int(given) if is_number and absf(given) <= 1.0e9 else null
		Kinds.REAL, Kinds.HEADING:
			return float(given) if is_number else null
		Kinds.MAP:
			return int(given) if is_number and given >= 0 and given <= 1.0e6 else null
		Kinds.YES:
			return given if given is bool else null
		Kinds.PLACE:
			return given if _is_place(given) or (given is Array and given.is_empty()) else null
		Kinds.PLACES:
			return given if given is Array and given.all(_is_place) else null
	# a thing: its number or its name
	if is_number:
		return int(given) if given >= 0 and given <= 1.0e6 and given == floorf(given) else null
	if given is String:
		return given.to_int() if given.is_valid_int() and given.to_int() >= 0 else given
	return null


static func _is_place(given: Variant) -> bool:
	return given is Array and given.size() == 3 and given.all(func(one: Variant) -> bool: return (one is float or one is int) and absf(one) <= 1.0e9)


func _records(given: Variant, table: Dictionary, where: String) -> Array:
	var out := []
	var number := 0
	for one: Variant in _array(given, where):
		var read := _fields(one, table, "%s[%d]" % [where, number])
		number += 1
		if not read.is_empty():
			out.append(read)
	return out


# "run", "shop" and "quest" name what the file has
func _check_names(steps: Array, where: String) -> void:
	for step: Dictionary in steps:
		match step.do:
			"run" when not lists.has(step.steps):
				problems.append("%s: there are no \"steps\" called \"%s\"" % [where, step.steps])
			"shop" when not shops.has(step.shop):
				problems.append("%s: there is no shop called \"%s\"" % [where, step.shop])
			"quest" when stage_of(step.quest, step.stage).is_empty():
				problems.append("%s: there is no quest \"%s\" with a stage \"%s\"" % [where, step.quest, step.stage])
			"if":
				_check_names(step.then, where)
				_check_names(step["else"], where)
			"ask":
				for choice: Dictionary in step.choices:
					_check_names(choice.do, where)


## A quest's stage by its name, {} when there is none
func stage_of(quest: String, stage: String) -> Dictionary:
	for one: Dictionary in quests.get(quest, {}).get("stages", []):
		if one.stage == stage:
			return one
	return {}


func _array(given: Variant, where: String) -> Array:
	if given is Array:
		return given
	problems.append("%s must be a list, [...]" % where)
	return []


func _dictionary(given: Variant, where: String) -> Dictionary:
	if given is Dictionary:
		return given
	problems.append("%s must be {...}" % where)
	return {}
