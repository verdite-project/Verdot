## A part of a Holyland story in the Inspector
@tool
extends "../../story/editing/story_part.gd"

const Words := preload("../api/story_words.gd")


func _kit() -> Kit:
	return load("res://addons/verdot/holyland/story/kit.gd").new() # (loaded here: the kit names the parts' classes)
