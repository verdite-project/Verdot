## An answer the player can give, and what follows
@tool
class_name ZeptarStoryChoice
extends "story_part.gd"


func _always() -> Dictionary:
	return Words.CHOICE
