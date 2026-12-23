## What all behaviours have. A behaviour is a script of a mod's that the game runs: one for the whole mod
## (HolylandModBehavior, mod.json's "script"), or one for each of its items that has one (HolylandItemBehavior and
## the others, an item's `behaviour` in Verdot). Its functions are called on the game's thread, in game time; one that
## takes long holds the game up (2 ms in a frame is said in the log; 2 s stops it).
@abstract
class_name HolylandBehavior
extends RefCounted

const GameLink := preload("game_link.gd")

## The game: words and choices, items, maps, sounds, the story, waiting
var game: HolylandGame
## The player
var player: HolylandPlayer
## The mod's own values, kept in the save (each save of the mod's has its own). Plain values only: numbers, text,
## true and false, and arrays and dictionaries of them (a whole number comes back as an int, as JSON keeps no
## difference). Shared by the mod's behaviours.
var save: Dictionary
## Its mod's folder name ("my-mod")
var mod_id := ""


## A game was begun or a save loaded (and when the scripts are reloaded): `save` is that game's
func on_loaded() -> void:
	pass


## Each game frame in play; seconds: game time since the last
func on_frame(_seconds: float) -> void:
	pass


## The player came into a map: its number now
func on_map_entered(_map: int) -> void:
	pass


## What the player chose for a setting of the mod (its mod.json's "settings"): a toggle's 0 or 1, a choice's place in its
## list from 0, a number
func setting(key: String) -> int:
	return GameLink.number("setting", [mod_id, key])


## Changes a setting as the player would, kept in the player's file: not for every frame
func set_setting(key: String, value: int) -> void:
	GameLink.ask("set_setting", [mod_id, key, value])


## Whether the player holds a key of the mod's (its mod.json's "keys")
func key_held(key: String) -> bool:
	return GameLink.yes("key_held", [mod_id, key])


## What the player has bound it to, for a message: "B"; "" nothing
func key_bound(key: String) -> String:
	return GameLink.text("key_bound", [mod_id, key])


## Keeps a line of text on the picture, in the game's font, while the HUD is shown: for a timer or a count. `named` is yours to change it
## by, "" as the text takes it away. at: where in the picture, 0 to 1 across and down. 64 letters at most, of the English alphabet.
## Gone when a game is begun or loaded.
func show_text(named: String, text: String, at := Vector2(0.5, 0.15)) -> void:
	var place := (at.clamp(Vector2.ZERO, Vector2.ONE) * 1000.0).round()
	GameLink.ask("show_text", [mod_id, named, text, int(place.x), int(place.y)])
