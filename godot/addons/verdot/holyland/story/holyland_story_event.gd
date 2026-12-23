## When something happens in the game, and what the story does then
@tool
class_name HolylandStoryEvent
extends "story_part.gd"


func _which() -> String:
	return "when"


func _kinds() -> Dictionary:
	var out := {}
	for kind: String in Words.EVENTS:
		out[kind] = Words.EVENTS[kind].fields
	return out


func _always() -> Dictionary:
	return Words.EVERY_EVENT
