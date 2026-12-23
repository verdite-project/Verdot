## Something to do, as the journal says it, which the step Quest begins and goes on with
@tool
class_name HolylandStoryQuest
extends "story_part.gd"


func _always() -> Dictionary:
	return {"name": [Words.NAME, Words.REQUIRED]}.merged(Words.QUEST)
