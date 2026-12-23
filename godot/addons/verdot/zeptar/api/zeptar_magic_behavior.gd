## The behaviour of one of the player's magics.
@abstract
class_name ZeptarMagicBehavior
extends ZeptarBehavior

## Its number: 0 to 17, or one a mod adds (game.magic_key says its name)
var magic := 0


## The player casts it. cast.cost is the magic points it is about to take, and may be changed.
func on_cast(_cast: ZeptarCast) -> void:
	pass


## A shot of it left the player's hand. A magic may send several, one after another or at once.
func on_shot(_shot: ZeptarShot) -> void:
	pass


## A shot of it flies on: every frame until it strikes or fades. shot.velocity turns it, shot.split makes more of it
func on_flight(_shot: ZeptarShot, _seconds: float) -> void:
	pass


## It is about to hurt a creature by hit.damage, which may be changed
func on_hit(_hit: ZeptarHit) -> void:
	pass
