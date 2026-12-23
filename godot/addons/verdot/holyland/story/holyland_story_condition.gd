## What must be so for an event, a choice or goods to be there
@tool
class_name HolylandStoryCondition
extends "story_part.gd"


func _which() -> String:
	return "is"


func _kinds() -> Dictionary:
	return Words.CONDITIONS


func _always() -> Dictionary:
	return {"not": [Words.YES, false]}
