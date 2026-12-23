## The mod's story as the Inspector shows it; its story.json is what the game reads (Zeptar's docs/MODS.md "A story without code")
@tool
class_name ZeptarStory
extends Resource

const Part := preload("story_part.gd")

## What happens. Of those about using a creature, an object, an item or a key, the first whose conditions hold happens, so put what
## is said later under what is said first.
@export var events: Array[ZeptarStoryEvent] = []
## Steps with names, which several events can run
@export var steps: Array[ZeptarStorySteps] = []
@export var shops: Array[ZeptarStoryShop] = []
## Creatures that stand, walk a path, wander or follow the player. Of those for one creature, the first whose conditions hold counts.
@export var people: Array[ZeptarStoryPerson] = []

var _others := {} # what else the file has, kept


func take(given: Dictionary) -> void:
	_others = given.duplicate(true)
	for known: String in ["events", "steps", "shops", "people"]:
		_others.erase(known)
	events.assign(Part.parts(given.get("events", []), "ZeptarStoryEvent"))
	people.assign(Part.parts(given.get("people", []), "ZeptarStoryPerson"))
	steps.assign(Part.parts(_listed(given.get("steps", {}), func(value: Variant) -> Dictionary: return {"steps": value}), "ZeptarStorySteps"))
	shops.assign(Part.parts(_listed(given.get("shops", {}), func(value: Variant) -> Dictionary: return value), "ZeptarStoryShop"))


func to_json() -> Dictionary:
	var out := {"format": 1}.merged(_others)
	if not events.is_empty():
		out.events = Part.written(events)
	for one: Dictionary in Part.written(steps):
		out.get_or_add("steps", {})[one.name] = one.get("steps", [])
	for one: Dictionary in Part.written(shops):
		var name: String = one.name
		one.erase("name")
		out.get_or_add("shops", {})[name] = one
	if not people.is_empty():
		out.people = Part.written(people)
	return out


# {"smithy": {...}} -> [{"name": "smithy", ...}]
static func _listed(given: Dictionary, fields: Callable) -> Array:
	return given.keys().map(func(name: String) -> Dictionary: return {"name": name}.merged(fields.call(given[name])))
