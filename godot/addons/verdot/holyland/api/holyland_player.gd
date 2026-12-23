## The player: `player` in each behaviour. HP and MP are the game's own numbers.
class_name HolylandPlayer
extends RefCounted

const GameLink := preload("game_link.gd")

const MOST_GOLD := 999999

## Where worn things go, and the weapon in hand
enum Slot { SHIELD, HELM, ARMOR, GAUNTLETS, BOOTS, RING, BRACELET, AMULET, WEAPON }

enum Ailment { POISON, PARALYSIS, DARKNESS, CURSE, SLOWNESS, MAGIC_SEAL }

var hp: int:
	get:
		return _number("player_hp")
	set(to):
		GameLink.ask("player_set_hp", [to])
var max_hp: int:
	get:
		return _number("player_max_hp")
var mp: int:
	get:
		return _number("player_mp")
	set(to):
		GameLink.ask("player_set_mp", [to])
var max_mp: int:
	get:
		return _number("player_max_mp")
## Where the player stands, in metres (Y up, as in Verdot's maps)
var position: Vector3:
	get:
		var at: Variant = GameLink.ask("player_position")
		return at if at is Vector3 else Vector3()


## The most HP and MP, strength and magic before what is worn adds to them. Changing one is for good, as a level or a fruit is.
var base_hp: int:
	get:
		return GameLink.number("player_get", ["base_hp"])
	set(to):
		GameLink.ask("player_set", ["base_hp", to])
var base_mp: int:
	get:
		return GameLink.number("player_get", ["base_mp"])
	set(to):
		GameLink.ask("player_set", ["base_mp", to])
var base_strength: int:
	get:
		return GameLink.number("player_get", ["base_strength"])
	set(to):
		GameLink.ask("player_set", ["base_strength", to])
var base_magic: int:
	get:
		return GameLink.number("player_get", ["base_magic"])
	set(to):
		GameLink.ask("player_set", ["base_magic", to])
## Strength and magic now, with what is worn
var strength: int:
	get:
		return GameLink.number("player_get", ["strength"])
var magic: int:
	get:
		return GameLink.number("player_get", ["magic"])
## 1 to 99. Setting it changes the number alone; gain_experience gives levels as the game does.
var level: int:
	get:
		return GameLink.number("player_get", ["level"])
	set(to):
		GameLink.ask("player_set", ["level", to])
var experience: int:
	get:
		return GameLink.number("player_get", ["experience"])
var gold: int:
	get:
		return GameLink.number("player_get", ["gold"])
	set(to):
		GameLink.ask("player_set", ["gold", to])
## Which way the player looks: degrees, 0 to -Z, as a Godot camera
var heading: float:
	get:
		return GameLink.number("player_heading") / 1000.0
	set(to):
		GameLink.ask("player_turn", [GameLink.turn_of(to)])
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


## Pushes the player, at so many metres a second (Y up; 30 at most each way), in place of what is left of the last push. On the ground it
## soon wears off, in the air it does not; up is a leap. Walls, floors and roofs stop them as ever.
func push(speed: Vector3) -> void:
	GameLink.ask("player_push", [speed])


## The way the player looks, along the ground
func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(heading))


## Experience, as for a kill, and the levels it brings
func gain_experience(amount: int) -> void:
	GameLink.ask("player_gain_experience", [maxi(amount, 0)])


## The item worn in a Slot, by name; "" none
func equipped(slot: Slot) -> String:
	return weapon() if slot == Slot.WEAPON else GameLink.text("player_equipped", [slot])


## Takes a carried weapon in hand, or puts a carried shield, armour or ring on, as the equipment screen does. False when it is neither or not
## carried.
func equip(item: Variant) -> bool:
	return GameLink.yes("equip", [HolylandGame.item_name(item)])


## Takes off what is worn, or puts away the weapon in hand. False when it is neither.
func take_off(item: Variant) -> bool:
	return GameLink.yes("take_off", [HolylandGame.item_name(item)])


## Whether it is worn or in hand
func is_wearing(item: Variant) -> bool:
	var name := HolylandGame.item_name(item)
	return name in worn() or name == weapon()


## Whether the player has it
func ailment(which: Ailment) -> int:
	return int(ailment_seconds(which) > 0.0)


## How long it lasts yet, 0 when they do not have it
func ailment_seconds(which: Ailment) -> float:
	return GameLink.number("ailment_left", [which]) / 1000.0


## Gives it, in place of what there was of it; no defence and no ward keeps it off. 2000 seconds are the most.
func afflict(which: Ailment, seconds: float) -> void:
	GameLink.ask("afflict", [which, clampi(roundi(seconds * 1000.0), 1, 2_000_000)])


func cure(which: Ailment) -> void:
	GameLink.ask("cure", [which])


## Uses a carried item at the next frame, as from the menu; the mods' scripts are told of it. False when it is not carried.
func use(item: Variant) -> bool:
	return GameLink.yes("use_item", [HolylandGame.item_name(item)])


## The magic in the left hand, a number of the game's; 0 none
func magic_in_hand() -> int:
	return GameLink.number("magic_in_hand")


## Takes a learned magic in the left hand, one of the game's or of a mod's, "" none. False when it is not learned, or not one for the hand.
func hold_magic(what: Variant) -> bool:
	return GameLink.yes("hold_magic", [str(what)])


## The level the player has a magic's spell at, 0 not learned: a number of the game's own ("12"; three to a spell). A mod's has one level.
func magic_level(of: Variant) -> int:
	return GameLink.number("magic_level", [str(of)])


## Teaches a magic: one of the game's spells, with those before it in its school, or a mod's ("my-mod/cold_fire"). The menus have it from
## then on, and saves keep it. False for an item's magic.
func teach(what: Variant) -> bool:
	return GameLink.yes("teach_magic", [str(what)])


## Takes a mod's magic from what the player knows, and out of the hand. False for one of the game's: those are never forgotten.
func forget(what: Variant) -> bool:
	return GameLink.yes("forget_magic", [str(what)])


## Casts a magic, any there is: "my-mod/blood_bolt" too. False when the player cannot now: too little MP, or the gauge still filling. No
## script is told of it.
func cast(what: Variant) -> bool:
	return GameLink.yes("cast_magic", [str(what)])


## Casts a magic for nothing: no MP, and the gauge need not be full nor is emptied. False when it cannot be, as one of fire under water.
func launch(what: Variant) -> bool:
	return GameLink.yes("launch_magic", [str(what)])


## HP back, to max_hp at most
func heal(amount: int) -> void:
	hp = mini(hp + maxi(amount, 0), max_hp)


## HP taken, as a hit is (to 0 at least; the game decides what 0 means)
func hurt(amount: int) -> void:
	GameLink.ask("player_hurt", [maxi(amount, 0)])


## MP back, to max_mp at most
func restore_mp(amount: int) -> void:
	mp = mini(mp + maxi(amount, 0), max_mp)


## The items worn now, by name
func worn() -> PackedStringArray:
	var names: Variant = GameLink.ask("player_worn")
	return PackedStringArray(str(names).split(",", false)) if names is String else PackedStringArray()


## The weapon in hand, by name; "" none
func weapon() -> String:
	var name: Variant = GameLink.ask("player_weapon")
	return name if name is String else ""


func _number(name: String) -> int:
	var number: Variant = GameLink.ask(name)
	return number if number is int else 0
