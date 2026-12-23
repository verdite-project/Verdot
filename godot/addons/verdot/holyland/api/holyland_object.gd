## An object of a map's: a door, chest, switch, sign or any other the map has. A handle that lasts: while its map is not
## loaded `here` is false and asking anything else of it is an error in the log, not a crash.
class_name HolylandObject
extends RefCounted

const GameLink := preload("game_link.gd")
const ROWS := 512 # (PORT_MODS_OBJECT_ROWS)

## The game's number for it: its map's times 512, and its row in the map's objects
var number: int
## The map it is in
var map: int:
	get:
		return number / ROWS
## Its row in the map's objects (the number Verdot's map gives it)
var row: int:
	get:
		return number % ROWS
## Whether its map is loaded now
var here: bool:
	get:
		return GameLink.ask("object_here", [number]) == true
## Where it stands, in metres
var position: Vector3:
	get:
		var at: Variant = GameLink.ask("object_position", [number])
		return at if at is Vector3 else Vector3()


## What it is: the game's number for the kind, as Verdot's Inspector shows it (4 a chest, 21 a barrel or a pot)
var kind: int:
	get:
		return GameLink.number("object_kind", [number])
## Whether a door, a chest or a lid is open
var open: bool:
	get:
		return GameLink.yes("object_open", [number])


func _init(of := 0) -> void:
	number = of


## Signals it as the map's switches and triggers do: a door opens (true) or closes (false), a chest opens, a switch
## turns. A kind that takes no signal does nothing.
func signal_it(on: bool) -> void:
	GameLink.ask("object_signal", [number, 1 if on else 0])
