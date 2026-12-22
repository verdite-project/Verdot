## An area of Shadow Tower in the editor, or (AreaData.SHARED) the kinds of item and object all areas share: the scene's root. Its things (record.gd) are nodes under it, a folder node for
## each list; the models are drawn from the files made from the player's disc and are not in the scene.
@tool
extends Node3D

const AreaData := preload("area_data.gd")
const Record := preload("record.gd")
const FOLDERS := {"creatures": "Creatures", "objects": "Objects", "items": "Items", "creature_types": "Creature Types", "blocks": "Blocks",
		"item_types": "Items", "object_types": "Object Kinds"}

@export_storage var number := AreaData.SHARED

var show_walked := false:
	set(shown):
		show_walked = shown
		for record in records():
			record.set_walked_shown(shown)


## What the area is on the disc. Its `problem` says when it could not be read.
func area_data() -> AreaData:
	return AreaData.of(number)


## Every record's node, wherever in the scene it was put
func records() -> Array[Record]:
	var out: Array[Record] = []
	_gather(self, out)
	return out


## The kinds of creature things here can be: the area's own, and those the mod took from other areas
func creature_kinds() -> Array:
	return range(area_data().count("creature_types")).filter(func(type: int) -> bool: return creature_model(type) != null)


func creature_title(type: int) -> String:
	var source := _source_of(type)
	return source[0].creature_type_name(source[1])


## null when the area has no such kind: the number is free
func creature_model(type: int) -> Mesh:
	var own := kind(type)
	if own != null and own.model_file != "":
		return area_data().model_in(own.model_file)
	var source := _source_of(type)
	return source[0].model("creature_%d" % source[1])


## Draws the things here again: a kind's model has changed
func draw_again() -> void:
	for record in records():
		if record.is_inside_tree():
			record.refresh()


## A number for the "model" or "icon" of the mod's that the item `of` has: one no item of the disc's or the mod's uses; -1
## when there is none
func free_item_number(of: Record, field: String) -> int:
	const PLACES := {"model": 127, "icon": 200} # (the game has a place for so many)
	var taken := {}
	for item in area_data().count("item_types"):
		taken[int(area_data().record("item_types", item).get(field, -1))] = true
	for record in records():
		if record != of and record.list == "item_types":
			taken[int(record.all_values()[field])] = true
	for number: int in PLACES[field]:
		if not taken.has(number):
			return number
	return -1


## The record of a kind of creature
func kind(type: int) -> Record:
	for record in records():
		if record.list == "creature_types" and record.index == type:
			return record
	return null


# [AreaData, number]: where a kind of creature's model and name are
func _source_of(type: int) -> Array:
	var record := kind(type)
	if record == null or record.copy_of == Record.ADDED:
		return [area_data(), type]
	return [AreaData.of(record.from_area) if record.from_area != Record.ADDED else area_data(), record.copy_of]


## Where a list's new records go
func folder(list: String) -> Node:
	var found := get_node_or_null(NodePath(FOLDERS[list]))
	return found if found != null else self


func _gather(node: Node, out: Array[Record]) -> void:
	for child in node.get_children():
		if child is Record:
			out.append(child)
		_gather(child, out)


func _get_configuration_warnings() -> PackedStringArray:
	var problem := area_data().problem
	return [] if problem == "" else [problem]
