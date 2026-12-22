## An object of an area's: a door, sign, lift or any other. A handle that lasts: while the player is in another area
## `here` is false, and anything else asked of it is 0 and a line in the log.
class_name ZeptarObject
extends RefCounted

const GameLink := preload("game_link.gd")

## Its area * 256 + its place in the area's objects
var number: int
var area: int:
	get:
		return number / 256
## Its place in the area's objects (Verdot's number for it)
var place: int:
	get:
		return number % 256
var here: bool:
	get:
		return GameLink.yes("object_here", [number])
## In metres. Set: it is there at once, until the area is left
var position: Vector3:
	get:
		return GameLink.place("object_position", [number])
	set(to):
		GameLink.ask("object_move_to", [number, to])
## What the game does with it, and where it is in doing it (a door: 0 shut)
var kind: int:
	get:
		return GameLink.number("object_get", [number, "kind"])
var state: int:
	get:
		return GameLink.number("object_get", [number, "state"])
## A door or gate that does not open when used
var locked: bool:
	get:
		return GameLink.yes("object_locked", [number])


func _init(of := 0) -> void:
	number = of


## A door or gate: unlocks it and opens it. False for anything else
func open() -> bool:
	return GameLink.yes("object_open", [number])
