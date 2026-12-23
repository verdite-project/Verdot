## An item lying in the area the player is in. A handle for now, not to be kept: once it is picked up `here` is false, and
## one that was dropped may then stand for the next.
class_name ZeptarGroundItem
extends RefCounted

const GameLink := preload("game_link.gd")

var number: int
var here: bool:
	get:
		return GameLink.yes("ground_item_here", [number])
## Its number among the game's items (ZeptarGame.item_name, item_key)
var item: int:
	get:
		return GameLink.number("ground_item_item", [number])
## What its mod calls it, "my-mod/coin"; "" for one of the disc's or a dropped one
var id: String:
	get:
		return GameLink.text("ground_item_id", [number])
## In metres
var position: Vector3:
	get:
		return GameLink.place("ground_item_position", [number])


func _init(of := 0) -> void:
	number = of


## Takes it away, as if it had been picked up: one of the area's own stays gone
func remove() -> void:
	GameLink.ask("ground_item_remove", [number])
