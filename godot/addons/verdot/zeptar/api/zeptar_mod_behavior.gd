## The behaviour of a whole mod: it hears what all of the game does.
@abstract
class_name ZeptarModBehavior
extends ZeptarBehavior


## The player used an item from the menu or a quick slot (keys that open a door and stay are not told of). use.used_up
## says whether one is taken away, and may be changed.
func on_item_used(_use: ZeptarUse) -> void:
	pass


func on_item_picked_up(_item: int) -> void:
	pass


## A creature came into play
func on_creature_spawned(_creature: ZeptarCreature) -> void:
	pass


## The player is about to hurt a creature by hit.damage, which may be changed
func on_creature_hurt(_hit: ZeptarHit) -> void:
	pass


## The player faces a creature and uses it. talk.game_talks = false keeps one of the game's own people from speaking
func on_creature_used(_talk: ZeptarTalk) -> void:
	pass


## A creature is free to begin its next action, and is about to choose it as its kind does. creature.walk_to(...), stand() or any
## other order here chooses instead.
func on_creature_choosing(_creature: ZeptarCreature) -> void:
	pass


func on_creature_killed(_creature: ZeptarCreature) -> void:
	pass


## The player is about to be hurt by hit.damage, which may be changed (0: not hurt)
func on_player_hurt(_hit: ZeptarHit) -> void:
	pass


## The player casts magic. cast.cost is the magic points it is about to take, and may be changed.
func on_magic_cast(_cast: ZeptarCast) -> void:
	pass


## A shot of any of the player's magic, or of a bow, left the hand
func on_magic_shot(_shot: ZeptarShot) -> void:
	pass


## The player used a door, a sign, or any other object
func on_object_used(_object: ZeptarObject) -> void:
	pass


## Something was put on or taken in hand, `item`, in place of `before`; -1 nothing. Also after a load, for each thing that is on
func on_equipped(_slot: ZeptarPlayer.Slot, _item: int, _before: int) -> void:
	pass


## The player pressed a key of the mod's (its mod.json's "keys") in play
func on_key_pressed(_key: String) -> void:
	pass
