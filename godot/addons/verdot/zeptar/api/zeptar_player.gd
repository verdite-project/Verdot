## The player: `player` in each behaviour.
class_name ZeptarPlayer
extends RefCounted

const GameLink := preload("game_link.gd")

enum Attribute { STRENGTH, SPEED, DEFENSE, BALANCE, SLASH, SMASH, PIERCE, SPIRIT, FOCUS, HARMONY, PURITY, PARTICLE, MELTING,
	SOUL }

## The places worn things and those in hand go
enum Slot { RIGHT_RING, RIGHT_BRACELET, GLOVES, RIGHT_HAND, RIGHT_RESERVE, AMULET = 7, HELMET, ARMOR, BOOTS, LEFT_RING = 13,
	LEFT_BRACELET, LEFT_HAND = 16, LEFT_RESERVE }

## 0 kills
var hp: int:
	get:
		return GameLink.number("player_get", ["hp"])
	set(to):
		GameLink.ask("player_set", ["hp", maxi(to, 0)])
var max_hp: int:
	get:
		return GameLink.number("player_get", ["max_hp"])
var mp: int:
	get:
		return GameLink.number("player_get", ["mp"])
	set(to):
		GameLink.ask("player_set", ["mp", maxi(to, 0)])
var max_mp: int:
	get:
		return GameLink.number("player_get", ["max_mp"])
## Creatures killed in this game
var kills: int:
	get:
		return GameLink.number("player_get", ["kills"])
## Where the feet stand, in metres
var position: Vector3:
	get:
		return GameLink.place("player_position")
## Which way the player looks: degrees, 0 to -Z, as a Godot camera
var heading: float:
	get:
		return GameLink.degrees_of(GameLink.number("player_heading"), false)
## The magic in the right and in the left hand, -1 none
var right_magic: int:
	get:
		return GameLink.number("magic_in_hand", [0])
var left_magic: int:
	get:
		return GameLink.number("magic_in_hand", [1])


func heal(amount: int) -> void:
	hp = mini(hp + maxi(amount, 0), max_hp)


func restore_mp(amount: int) -> void:
	mp = mini(mp + maxi(amount, 0), max_mp)


## As a hit: the screen shakes and worn armour wears. No script is told of it.
func hurt(amount: int) -> void:
	GameLink.ask("player_hurt", [maxi(amount, 0)])


## The item in a Slot, -1 none
func equipped(slot: Slot) -> int:
	return GameLink.number("player_equipment", [slot])


## The weapon in the right hand, -1 none
func weapon() -> int:
	return equipped(Slot.RIGHT_HAND)


## All that is worn or in hand
func worn() -> Array[int]:
	var out: Array[int] = []
	for slot: Slot in Slot.values():
		if slot != Slot.RIGHT_RESERVE and slot != Slot.LEFT_RESERVE and equipped(slot) >= 0:
			out.append(equipped(slot))
	return out


## An attribute as it is now, with what is worn
func attribute(which: Attribute) -> int:
	return GameLink.number("player_attribute", [which])


## Raises an attribute for good (a number below 0 lowers it)
func raise(which: Attribute, by := 1) -> void:
	GameLink.ask("player_raise", [which, by])
