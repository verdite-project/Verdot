## An item's behaviour: one made for each of the mod's items that has it as its `behaviour`.
@abstract
class_name HolylandItemBehavior
extends HolylandBehavior

## The item's name ("my-mod/blood_gem", or "6" for one of the game's own that the mod changed)
var item := ""
## Whether it is worn or in hand, as on_put_on and on_taken_off have it: what an item does all the time it is worn is an on_frame that asks this
var is_worn := false


## The player put it on or took it in hand; also after a load, when they have it on
func on_put_on() -> void:
	pass


## They took it off, or put it away
func on_taken_off() -> void:
	pass


## The player used it (carried items)
func on_use() -> void:
	pass


## The player is about to use it: use.used_up and use.refused may be changed
func on_using(_use: HolylandUse) -> void:
	pass
