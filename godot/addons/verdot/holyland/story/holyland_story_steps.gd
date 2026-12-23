## Steps with a name, for the step Run
@tool
class_name HolylandStorySteps
extends "story_part.gd"


func _always() -> Dictionary:
	return {"name": [Words.NAME, Words.REQUIRED], "steps": [Words.STEPS_LIST, []]}
