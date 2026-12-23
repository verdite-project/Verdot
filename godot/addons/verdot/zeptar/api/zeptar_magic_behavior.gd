## The behaviour of one of the player's magics.
@abstract
class_name ZeptarMagicBehavior
extends ZeptarBehavior

## Its number: 0 to 17, or one a mod adds (game.magic_key says its name)
var magic := 0


## The player casts it. cast.cost is the magic points it is about to take, and may be changed.
func on_cast(_cast: ZeptarCast) -> void:
	pass


## It is about to hurt a creature by hit.damage, which may be changed
func on_hit(_hit: ZeptarHit) -> void:
	pass
