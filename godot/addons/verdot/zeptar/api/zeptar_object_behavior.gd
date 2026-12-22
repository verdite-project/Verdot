## An object's behaviour. Its on_frame is called only while the player is in the object's area.
@abstract
class_name ZeptarObjectBehavior
extends ZeptarBehavior

var object: ZeptarObject


## The player used it, facing it; the game then does what it does itself
func on_use() -> void:
	pass
