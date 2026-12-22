## What all behaviours have. A behaviour is a script of a mod's that the game runs: one for the whole mod
## (ZeptarModBehavior, the mod's Script in Verdot's Mod tab), or one for a record that has it as its Behaviour in the
## Inspector: an item (ZeptarItemBehavior), a kind of creature or one creature (ZeptarCreatureBehavior), or an object
## (ZeptarObjectBehavior). The game waits while its functions run: 2 ms in a frame is said in the log, 2 s stops it.
@abstract
class_name ZeptarBehavior
extends RefCounted

const GameLink := preload("game_link.gd")

## The game: messages, items, warps, waiting
var game: ZeptarGame
var player: ZeptarPlayer
## The mod's own values, kept with the save. Plain values only: numbers, text, true and false, and arrays and
## dictionaries of them (whole numbers come back as ints). Shared by the mod's behaviours.
var save: Dictionary
## Its mod's folder name ("my-mod")
var mod_id := ""


## A game was begun or a save loaded (and when the scripts are reloaded): `save` is that game's
func on_loaded() -> void:
	pass


## Each frame of play; seconds: since the last
func on_frame(_seconds: float) -> void:
	pass


## The player came into an area
func on_area_entered(_area: int) -> void:
	pass


## What the player chose for a setting of the mod (its mod.json's "settings"): a toggle's 0 or 1, a choice's place in its
## list from 0, a number
func setting(key: String) -> int:
	return GameLink.number("setting", [mod_id, key])


## Changes a setting as the player would, kept at once in the player's file: not for every frame
func set_setting(key: String, value: int) -> void:
	GameLink.ask("set_setting", [mod_id, key, value])


## Whether the player holds a key of the mod's (its mod.json's "keys")
func key_held(key: String) -> bool:
	return GameLink.yes("key_held", [mod_id, key])


## What the player has bound it to, for a message: "B"; "" nothing
func key_bound(key: String) -> String:
	return GameLink.text("key_bound", [mod_id, key])
