## A shop, which the step Shop opens by its name
@tool
class_name HolylandStoryShop
extends "story_part.gd"


func _always() -> Dictionary:
	return {"name": [Words.NAME, Words.REQUIRED]}.merged(Words.SHOP)
