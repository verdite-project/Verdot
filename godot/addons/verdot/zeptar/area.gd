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
