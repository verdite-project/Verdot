## The player: `player` in each behaviour.
class_name ZeptarPlayer
extends RefCounted

const GameLink := preload("game_link.gd")

enum Attribute { STRENGTH, SPEED, DEFENSE, BALANCE, SLASH, SMASH, PIERCE, SPIRIT, FOCUS, HARMONY, PURITY, PARTICLE, MELTING,
	SOUL }

## The places worn things and those in hand go
enum Slot { RIGHT_RING, RIGHT_BRACELET, GLOVES, RIGHT_HAND, RIGHT_RESERVE, AMULET = 7, HELMET, ARMOR, BOOTS, LEFT_RING = 13,
	LEFT_BRACELET, LEFT_HAND = 16, LEFT_RESERVE }

enum Hand { RIGHT, LEFT }

## What ails the player for a time, then what helps them. Poison has a strength of 1 to 3; paralysis 1, no walking, or 2, no turning, magic or
## menu either; a torch 1 or 2. UNSEALED is magic in spite of what is worn that forbids it.
enum Ailment { POISON, PARALYSIS, DARKNESS, SLOWNESS, CURSE, TORCH, CREATURES_HALTED, FIRE_WARD, POISON_WARD, ATTACK_BOOST, LIGHT, ACID_WARD,
	UNSEALED }

const ANY_SLOT := -1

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
## How fast the player walks: 1 as the game has it, up to 4. It is not in a save: set it in on_loaded.
var pace: float:
	get:
		return GameLink.number("player_pace") / 100.0
	set(to):
		GameLink.ask("player_set_pace", [roundi(clampf(to, 0.0, 4.0) * 100.0)])
## Whether they stand on something: not in the air, nor in water
var on_ground: bool:
	get:
		return GameLink.yes("player_on_ground")
## The magic in the right and in the left hand, -1 none
var right_magic: int:
	get:
		return GameLink.number("magic_in_hand", [0])
var left_magic: int:
	get:
		return GameLink.number("magic_in_hand", [1])

## Pushes the player, at so many metres a second (Y up; 30 at most each way), in place of what is left of the last push. On the ground it
## soon wears off, in the air it does not; up is a leap. Walls, floors and roofs stop them as ever.
func push(speed: Vector3) -> void:
	GameLink.ask("player_push", [speed])


## The way the player looks, along the ground
func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(heading))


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


## Whether it is worn or in hand: an item's number, or its name
func is_wearing(item: Variant) -> bool:
	return (GameLink.number("item_number", [item]) if item is String else item) in worn()


## Puts on, or takes in hand, something the player has, by the equipment screen's rules: a suit of armour takes the gloves and boots off, a weapon
## for two hands the shield. Without a slot it goes where it belongs, an empty place first; a weapon in the hand. False: they have none, or it is broken.
func equip(item: Variant, slot := ANY_SLOT) -> bool:
	return GameLink.yes("player_equip", [item, slot])


func take_off(slot: Slot) -> void:
	GameLink.ask("player_take_off", [slot])


## Takes a magic in a hand, whether or not its ring has it: a number, "my-mod/frost", or -1 for none. False: there is no ring on that hand.
## Another ring there puts it away again.
func hold_magic(magic: Variant, hand := Hand.RIGHT) -> bool:
	return GameLink.yes("player_hold_magic", [hand, magic])


## Lets go the magic a hand holds, for no MP and without the gauge; its ring wears as from any cast. on_magic_cast is not told, a magic's
## on_shot is. False when the hand holds none, also for a moment after hold_magic, or its
## last one is still going out.
func launch(hand := Hand.RIGHT) -> bool:
	return GameLink.yes("player_launch", [hand])


## Its strength, 0 when the player does not have it
func ailment(which: Ailment) -> int:
	return GameLink.number("player_ailment", [which])


## How long it lasts yet
func ailment_seconds(which: Ailment) -> float:
	return GameLink.number("player_ailment_left_ms", [which]) / 1000.0


## Gives it, in place of what there was of it; nothing that is worn keeps it off. 3000 seconds are the most.
func afflict(which: Ailment, seconds: float, strength := 1) -> void:
	GameLink.ask("player_afflict", [which, clampi(roundi(seconds * 1000.0), 1, 3_000_000), clampi(strength, 1, 3)])


func cure(which: Ailment) -> void:
	GameLink.ask("player_cure", [which])


## An attribute as it is now, with what is worn
func attribute(which: Attribute) -> int:
	return GameLink.number("player_attribute", [which])


## Raises an attribute for good (a number below 0 lowers it)
func raise(which: Attribute, by := 1) -> void:
	GameLink.ask("player_raise", [which, by])
