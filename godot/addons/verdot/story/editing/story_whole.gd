## The mod's story as the Inspector shows it; its story.json is what the game reads. Each game's class has the lists `events`, `steps`,
## `shops`, `quests`, `music` and `people`, of its own classes.
@tool
extends Resource

const Kit := preload("story_kit.gd")

var _others := {} # what else the file has, kept


## How its game has things
func _kit() -> Kit:
	return null


func take(given: Dictionary) -> void:
	_others = given.duplicate(true)
	for known: String in ["events", "steps", "shops", "quests", "music", "people"]:
		_others.erase(known)
	get("events").assign(_kit().parts(given.get("events", []), "Event"))
	get("music").assign(_kit().parts(given.get("music", []), "Music"))
	get("people").assign(_kit().parts(given.get("people", []), "Person"))
	get("steps").assign(_kit().parts(_listed(given.get("steps", {}), func(value: Variant) -> Dictionary: return {"steps": value}), "Steps"))
	get("shops").assign(_kit().parts(_listed(given.get("shops", {}), _as_it_is), "Shop"))
	get("quests").assign(_kit().parts(_listed(given.get("quests", {}), _as_it_is), "Quest"))


func to_json() -> Dictionary:
	var out := {"format": 1}.merged(_others)
	if not get("events").is_empty():
		out.events = _kit().written(get("events"))
	for one: Dictionary in _kit().written(get("steps")):
		out.get_or_add("steps", {})[one.name] = one.get("steps", [])
	for list: String in ["shops", "quests"]:
		for one: Dictionary in _kit().written(get(list)):
			var name: String = one.name
			one.erase("name")
			out.get_or_add(list, {})[name] = one
	for list: String in ["music", "people"]:
		if not get(list).is_empty():
			out[list] = _kit().written(get(list))
	return out


static func _as_it_is(value: Variant) -> Dictionary:
	return value


# {"smithy": {...}} -> [{"name": "smithy", ...}]
static func _listed(given: Dictionary, fields: Callable) -> Array:
	return given.keys().map(func(name: String) -> Dictionary: return {"name": name}.merged(fields.call(given[name])))
