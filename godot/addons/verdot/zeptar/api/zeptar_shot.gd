## A shot of the player's magic, from when it leaves the hand until it strikes or fades. A handle, not the shot: once it is gone
## `is_flying()` is false, and what is asked of it is 0. The game moves it and finds what it strikes; what a script sets here it
## goes on with. What flies with it (its light, its trail) is the game's and follows by itself.
class_name ZeptarShot
extends RefCounted

const GameLink := preload("game_link.gd")

var handle: int
## The number of the magic it is of (game.magic_key says the name of a mod's)
var magic: int

## In metres
var position: Vector3:
	get:
		return GameLink.place("shot_position", [handle])
	set(to):
		GameLink.ask("shot_move_to", [handle, to])
## Metres a second, up to 40. Set: it turns that way as well
var velocity: Vector3:
	get:
		return GameLink.place("shot_velocity", [handle])
	set(to):
		GameLink.ask("shot_set_velocity", [handle, to])
## 1 as its model is made, up to 7. Set: how wide it strikes changes with it. Some magics grow or shrink on their own as well
var size: float:
	get:
		return GameLink.number("shot_size", [handle]) / 100.0
	set(to):
		GameLink.ask("shot_set_size", [handle, roundi(to * 100.0)])
## Until it fades by itself. Set: up to 60
var seconds_left: float:
	get:
		return GameLink.number("shot_time_left_ms", [handle]) / 1000.0
	set(to):
		GameLink.ask("shot_set_time_left_ms", [handle, roundi(to * 1000.0)])


func _init(of: int, magic_number: int) -> void:
	handle = of
	magic = magic_number


func is_flying() -> bool:
	return GameLink.yes("shot_is_flying", [handle])


## Another one like it, from where it is; null when the game has no room for more. Its magic's on_shot is not told of it, on_flight is.
func split(its_velocity: Vector3) -> ZeptarShot:
	var made := GameLink.number("shot_split", [handle, its_velocity])
	if made == 0:
		return null
	var shot := ZeptarShot.new(made, magic)
	GameLink.scripts().follow_shot(shot)
	return shot


## It is gone at once, and strikes nothing
func end() -> void:
	GameLink.ask("shot_end", [handle])
