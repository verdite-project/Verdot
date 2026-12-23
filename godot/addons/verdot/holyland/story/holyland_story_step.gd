## Something a story does: someone speaks, a door opens, the player is given an item
@tool
class_name HolylandStoryStep
extends "story_part.gd"


func _which() -> String:
	return "do"


func _kinds() -> Dictionary:
	return Words.steps_of(Words)
