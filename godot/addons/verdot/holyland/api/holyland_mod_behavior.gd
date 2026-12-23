## The behaviour of a whole mod: mod.json's "script". It hears what all of the game does.
@abstract
class_name HolylandModBehavior
extends HolylandBehavior


## The player used a carried item (any, the game's own too): its name
func on_item_used(_item: String) -> void:
	pass


## The player's weapon or magic hurt an enemy (hit.by_weapon, hit.magic say which)
func on_enemy_hit(_hit: HolylandHit) -> void:
	pass


## The player cast magic (any, the game's own too): its name
func on_magic_cast(_magic: String) -> void:
	pass


## The player was hurt
func on_player_hit(_hit: HolylandHit) -> void:
	pass


## The player is about to hurt an enemy by hit.damage, which may be changed (0: not hurt)
func on_enemy_hurting(_hit: HolylandHit) -> void:
	pass


## An enemy or a trap is about to hurt the player by hit.damage, which may be changed (0: not hurt)
func on_player_hurting(_hit: HolylandHit) -> void:
	pass


## An enemy, or one of the game's people, came into play
func on_enemy_appeared(_enemy: HolylandEnemy) -> void:
	pass


func on_enemy_killed(_enemy: HolylandEnemy) -> void:
	pass


## Each game frame, one of a kind that thinks is free to act: give it an order (walk_to, attack...), as its own on_think does, which is
## asked first
func on_enemy_thinking(_enemy: HolylandEnemy) -> void:
	pass


## The player uses an enemy or one of the game's people. talk.game_talks = false keeps the game from giving them its words.
func on_enemy_used(_talk: HolylandTalk) -> void:
	pass


## The player uses a door, a chest, a sign or any other object. use.game_uses = false keeps the game from it.
func on_object_used(_use: HolylandObjectUse) -> void:
	pass


## The player is about to use a carried item: use.used_up and use.refused may be changed
func on_item_using(_use: HolylandUse) -> void:
	pass


## The player picked up an item, lying about or in a chest: its name
func on_item_picked_up(_item: String) -> void:
	pass


## The player is about to cast magic: cast.cost and cast.refused may be changed
func on_magic_casting(_cast: HolylandCast) -> void:
	pass


## Something was put on or taken in hand, `item`, in place of `before`; "" nothing. Also after a load, for each thing that is on
func on_equipped(_slot: HolylandPlayer.Slot, _item: String, _before: String) -> void:
	pass


## The player pressed a key of the mod's (its mod.json's "keys") in play
func on_key_pressed(_key: String) -> void:
	pass
