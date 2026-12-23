## An item's behaviour: a carried one's on_use, a weapon's on_hit while it is in the right hand, a worn one's on_put_on,
## on_taken_off and on_player_hurt while it is worn.
@abstract
class_name ZeptarItemBehavior
extends ZeptarBehavior

## The item's number
var item := 0
## Whether it is worn or in hand, as on_put_on and on_taken_off have it: what an item does all the time it is worn is an on_frame that asks this
var is_worn := false


## The player put it on or took it in hand; also after a load, when they have it on
func on_put_on() -> void:
	pass


## They took it off, or it broke
func on_taken_off() -> void:
	pass


## The player used it. use.used_up says whether one is taken away (false when the game itself has no use for it), and may
## be changed.
func on_use(_use: ZeptarUse) -> void:
	pass


func on_picked_up() -> void:
	pass


## In the right hand as the player is about to hurt a creature by hit.damage, which may be changed (hit.by_magic: with
## magic, not the weapon itself)
func on_hit(_hit: ZeptarHit) -> void:
	pass


## Worn, or in either hand, as the player is about to be hurt by hit.damage, which may be changed
func on_player_hurt(_hit: ZeptarHit) -> void:
	pass
