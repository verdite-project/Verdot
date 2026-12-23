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
## Where it stands, in metres. Set: it is there at once, and takes along who stands on it; until its map is left
var position: Vector3:
	get:
		return GameLink.place("object_position", [number])
	set(to):
		GameLink.ask("object_move_to", [number, to])
## How it is turned, as a Node3D's is
var rotation_degrees: Vector3:
	get:
		return GameLink.place("object_rotation", [number])
	set(to):
		GameLink.ask("object_turn_to", [number, to])
## How large it is, 0.01 to 100 each way; what is in the player's way grows with it
var scale: Vector3:
	get:
		return GameLink.place("object_scale", [number])
	set(to):
		GameLink.ask("object_set_scale", [number, to])
## Whether it is there: one that is not is neither seen nor in the way. The game remembers it, in saves too
var shown: bool:
	get:
		return GameLink.yes("object_shown", [number])
	set(to):
		GameLink.ask("object_show", [number, to])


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


## Moves it there in so many seconds, at one pace, with who stands on it; turning to `turned` on the way (degrees) if that is said.
## The signal comes when it is there: await gate.move_to(up, 3.0). One begun before ends where it is.
func move_to(place: Vector3, seconds: float, turned: Variant = null) -> Signal:
	var scripts := GameLink.scripts()
	return scripts.glide(self, place, turned, seconds) if scripts != null else Signal()


## Begins one of its kind's motions (0 to 7), once or over and over; false when its kind has none of that number. From then on it does
## nothing by itself, until let_go().
func play(motion: int, over_and_over := false) -> bool:
	return GameLink.yes("object_play", [number, motion, over_and_over])


## Whether a motion of play() still runs
func is_playing() -> bool:
	return GameLink.yes("object_playing", [number])


## After play(): it does again what its kind does
func let_go() -> void:
	GameLink.ask("object_let_go", [number])


## Breaks it as a blow does; false when its kind does not break
func shatter() -> bool:
	return GameLink.yes("object_break", [number])


## Its colours times this one's: white leaves them as they are, `alpha` lets what is behind shine through
func tint(colour: Color) -> void:
	GameLink.ask("object_tint", [number, Vector3(colour.r, colour.g, colour.b), roundi(clampf(colour.a, 0.0, 1.0) * 100.0)])


## Signals it as the map's switches and triggers do: a door opens (true) or closes (false), a chest opens, a switch
## turns. A kind that takes no signal does nothing.
func signal_it(on: bool) -> void:
	GameLink.ask("object_signal", [number, 1 if on else 0])
