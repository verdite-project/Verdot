## A sound of a mod's own file being heard, from `game.play_file` or `game.play_file_at`: `var bell := game.play_file("my-mod/sounds/bell.ogg")`
class_name HolylandSound
extends RefCounted

const GameLink := preload("game_link.gd")

## 1 is as the file has it
var loudness := 1.0:
	set(to):
		loudness = maxf(to, 0.0)
		if not has_place:
			GameLink.ask("set_file_loudness", [_number, loudness])
## Whether it comes from `place`, louder the nearer the player is
var has_place := false
## In metres; it may be moved
var place := Vector3.ZERO
## How far it is heard, in metres
var reach := 20.0

var _number: int


func _init(number: int) -> void:
	_number = number


## False when it is over, or was stopped
func is_heard() -> bool:
	return GameLink.yes("is_file_heard", [_number])


func stop() -> void:
	GameLink.ask("stop_file", [_number])


## (each frame, by scripts_main.gd)
func hear(player: HolylandPlayer) -> void:
	GameLink.ask("place_file", [_number, place, reach, loudness, player.position, player.heading])
