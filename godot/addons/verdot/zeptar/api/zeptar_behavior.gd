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


## Keeps a line of text on the picture during play, for a timer or a count: `named` is yours to change it by, "" takes it away.
## at: where in the picture, 0 to 1 across and down; the text's middle is there at 0.5, its right end at 1. Gone when a game is
## begun or loaded.
func show_text(named: String, text: String, at := Vector2(0.5, 0.15)) -> void:
	var place := (at.clamp(Vector2.ZERO, Vector2.ONE) * 1000.0).round()
	GameLink.ask("show_text", [mod_id, named, text, int(place.x), int(place.y)])


## Keeps a picture on the screen over the game, over what is there and under the texts: a PNG file in the mod's folder, "ui/heart.png". `named` as
## in show_text. at: 0 to 1 across and down, its left edge at the picture's left at 0, its right edge at the right at 1. height: of the
## screen's; its own shape says how wide it is. part: how much of it is shown from the left, 0 to 1, for a bar. Shown again under the same
## name it takes the place of the one before. Gone when a game is begun or loaded. False: there is no such picture, or no room for it.
func show_picture(named: String, file: String, at := Vector2(0.5, 0.5), height := 0.2, part := 1.0) -> bool:
	var place := (at.clamp(Vector2.ZERO, Vector2.ONE) * 1000.0).round()
	return GameLink.yes("show_picture", [mod_id, named, file, int(place.x), int(place.y), roundi(clampf(height, 0.0, 1.0) * 1000.0),
			roundi(clampf(part, 0.0, 1.0) * 1000.0)])


func hide_picture(named: String) -> void:
	GameLink.ask("hide_picture", [mod_id, named])
