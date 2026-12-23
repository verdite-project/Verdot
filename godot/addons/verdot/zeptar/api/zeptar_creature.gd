## A creature in play. A handle, not the creature: once it is gone (dead and cleared away, or its area left) `alive` is
## false, and anything else asked of it is 0 and a line in the log.
class_name ZeptarCreature
extends RefCounted

const GameLink := preload("game_link.gd")

var handle: int

## In play and not dying
var alive: bool:
	get:
		return GameLink.yes("creature_alive", [handle])
var hp: int:
	get:
		return _number("hp")
	set(to):
		GameLink.ask("creature_set_hp", [handle, maxi(to, 1)])
var max_hp: int:
	get:
		return _number("max_hp")
## The game's number for its kind, by which the game names it; -1 for one the game does not name
var kind: int:
	get:
		return _number("kind")
var name: String:
	get:
		return GameLink.text("creature_name", [handle])
## What its mod calls it: "my-mod/guard" of one a mod adds, "" of the disc's own
var id: String:
	get:
		return GameLink.text("creature_id", [handle])
## The new kind of creature it is: "my-mod/stone_maid", "" when its kind is the disc's
var type_key: String:
	get:
		return GameLink.text("creature_type_key", [handle])
## Its place in the area's creatures (Verdot's number for it)
var place: int:
	get:
		return _number("place")
## Its place in the area's creature types
var type: int:
	get:
		return _number("type")
## Where it stands, in metres. Set: it is there at once, whether there is a floor or not
var position: Vector3:
	get:
		return GameLink.place("creature_position", [handle])
	set(to):
		GameLink.ask("creature_move_to", [handle, to])
## Which way it faces, degrees as in Verdot's areas. Set: at once
var facing: float:
	get:
		return GameLink.degrees_of(_number("facing"), true)
	set(to):
		GameLink.ask("creature_turn", [handle, GameLink.turn_of(to, true), true])
## How far the player is along the ground, in metres
var player_distance: float:
	get:
		return _number("player_distance") / 1000.0
## It has noticed the player
var noticed: bool:
	get:
		return _number("noticed") == 1
## The number of the action it does now, -1 between two
var action: int:
	get:
		return _number("action")


func _init(of := 0) -> void:
	handle = of


## As a hit of the player's for just that many hit points: it flinches, dies, drops things and counts as killed, and one
## the game talks to answers it. One the game keeps from harm is not hurt. No on_hurt is called for it.
func hurt(amount: int) -> void:
	GameLink.ask("creature_hurt", [handle, clampi(amount, 0, 32767)])


func kill() -> void:
	hurt(32767)


## The actions its type has, by the game's numbers for what they do (0 to 2 stand or turn, 16 to 22 move, 32 strikes, 48
## shoots, 64 flinches, 80 dies; the rest are the area's own). The same number may be there more than once.
func actions() -> Array[int]:
	return GameLink.numbers("creature_actions", [handle])


## Begins one now: its place in actions(). Turn it first (turn_to), as an action that moves goes where it is turned to.
func act(which: int) -> void:
	GameLink.ask("creature_act", [handle, which])


## Orders. Each begins one action now, a step or two long, so give it again whenever the creature chooses (on_choose):
## `if not creature.walk_to(gate): creature.stand()`. false: its kind has no such action, and it goes on as it was.
## It walks straight there, along the walls it meets, and out of the part of the map its kind keeps to.
func walk_to(at: Vector3) -> bool:
	return _go("walk", at)


func run_to(at: Vector3) -> bool:
	return _go("run", at)


func walk_to_player() -> bool:
	return _go("walk", GameLink.place("player_position"))


func run_to_player() -> bool:
	return _go("run", GameLink.place("player_position"))


func face_player() -> void:
	turn_to(GameLink.place("player_position"))


func stand() -> bool:
	return _begin("stand")


## Strikes at the player: which of its ways to, from 0. It hits only from as near as the game's own blow would.
func attack(which := 0) -> bool:
	face_player()
	return _begin("attack", which)


## Shoots, breathes or casts at the player
func shoot(which := 0) -> bool:
	face_player()
	return _begin("shoot", which)


## What its actions turn it to, from where it stands
func turn_to(at: Vector3) -> void:
	var to := at - position
	GameLink.ask("creature_turn", [handle, GameLink.turn_of(rad_to_deg(atan2(to.x, to.z)), false), false])


## Drops an item where it stands: a number, or "my-mod/moon_blade"
func drop(item: Variant) -> void:
	GameLink.ask("creature_drop", [handle, item])


func is_same(other: ZeptarCreature) -> bool:
	return other != null and other.handle == handle


func _go(how: String, at: Vector3) -> bool:
	turn_to(at)
	GameLink.ask("creature_roam", [handle])
	return _begin(how)


func _begin(what: String, which := 0) -> bool:
	var found: Variant = GameLink.ask("creature_find_action", [handle, what, which])
	if not found is int or found < 0:
		return false
	act(found)
	return true


func _number(what: String) -> int:
	return GameLink.number("creature_get", [handle, what])
