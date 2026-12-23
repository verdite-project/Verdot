## A creature's behaviour: one is made for each creature with it while it is in play, whether the creature itself has it or
## its kind in this area.
@abstract
class_name ZeptarCreatureBehavior
extends ZeptarBehavior

var creature: ZeptarCreature


## It came into play
func on_spawn() -> void:
	pass


## The player is about to hurt it by hit.damage, which may be changed
func on_hurt(_hit: ZeptarHit) -> void:
	pass


## The player faces it and uses it. talk.game_talks = false keeps one of the game's own people from speaking
func on_use(_talk: ZeptarTalk) -> void:
	pass


## It is dying (on_frame goes on until it is cleared away)
func on_death() -> void:
	pass


## Its last action is done, and it is about to choose the next as its kind does. creature.act(...) here chooses instead;
## with none, the game's own choice stands.
func on_choose() -> void:
	pass
