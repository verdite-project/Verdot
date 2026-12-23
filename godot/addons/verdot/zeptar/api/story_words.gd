## What a mod's story.json may say (Zeptar's docs/MODS.md "A story without code"): the events, steps, conditions and shops there
## are, each with its fields. The game reads the file by these tables, and Verdot's Inspector shows them. A new step is a line
## here and a function `_do_<its name>` in story.gd; a condition is a line and an `_is_<its name>`.
##
## The kinds of fields: ../../story/story_words.gd.
extends "../../story/story_words.gd"

const AILMENT := "ailment" # by name, "poison": what ails the player, or helps them, for a time

## "when" of an event. `one`: only the first whose conditions hold happens, so what someone says later stands under what they say first.
const EVENTS := {
	"game_begun": {"about": "", "one": false, "fields": {}},
	"area_entered": {"about": "area", "one": false, "fields": {}},
	"came_near": {"about": "area", "one": false, "fields": {"position": [PLACE, REQUIRED], "reach": [NUMBER, 2000]}},
	"creature_used": {"about": "creature", "one": true, "fields": {"creature": [CREATURE, REQUIRED]}},
	"creature_killed": {"about": "creature", "one": false, "fields": {"creature": [CREATURE, REQUIRED]}},
	"object_used": {"about": "object", "one": true, "fields": {"object": [OBJECT, REQUIRED]}},
	"item_used": {"about": "item", "one": true, "fields": {"item": [ITEM, REQUIRED], "used_up": [YES, false]}},
	"item_picked_up": {"about": "item", "one": false, "fields": {"item": [ITEM, REQUIRED]}},
	"put_on": {"about": "item", "one": false, "fields": {"item": [ITEM, REQUIRED]}},
	"key_pressed": {"about": "", "one": true, "fields": {"key": [NAME, REQUIRED]}},
}
const EVERY_EVENT := {"area": [AREA, ""], "once": [YES, false], "if": [CONDITIONS_LIST, []], "do": [STEPS_LIST, []]}

## "do" of a step. A creature or object left out is the one the event is about.
const STEPS := {
	"say": {"text": [WORDS, REQUIRED], "title": [TEXT, ""]},
	"ask": {"text": [WORDS, REQUIRED], "title": [TEXT, ""], "choices": [CHOICES_LIST, REQUIRED]},
	"notice": {"text": [TEXT, REQUIRED]},
	"show_text": {"name": [NAME, REQUIRED], "text": [TEXT, ""], "across": [REAL, 0.5], "down": [REAL, 0.15]},
	"give": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"take": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"mark": {"name": [NAME, REQUIRED], "to": [NUMBER, 1]},
	"add": {"name": [NAME, REQUIRED], "by": [NUMBER, 1]},
	"flag": {"flag": [NUMBER, REQUIRED], "on": [YES, true]},
	"warp": {"area": [AREA, REQUIRED], "position": [PLACE, []], "heading": [HEADING, 0]},
	"sound": {"sound": [NUMBER, REQUIRED], "volume": [NUMBER, 128]},
	"wait": {"seconds": [REAL, REQUIRED]},
	"open": {"object": [OBJECT, ""]},
	"remove": {"object": [OBJECT, ""]},
	"move": {"object": [OBJECT, ""], "position": [PLACE, REQUIRED], "seconds": [REAL, 0.0]},
	"show": {"object": [OBJECT, ""], "shown": [YES, true]},
	"spawn": {"creature": [CREATURE, REQUIRED], "position": [PLACE, []]},
	"face_player": {"creature": [CREATURE, ""]},
	"walk": {"creature": [CREATURE, ""], "position": [PLACE, REQUIRED], "seconds": [REAL, 10.0]},
	"hurt": {"creature": [CREATURE, ""], "by": [NUMBER, REQUIRED]},
	"kill": {"creature": [CREATURE, ""]},
	"hurt_player": {"by": [NUMBER, REQUIRED]},
	"spend_mp": {"by": [NUMBER, REQUIRED]},
	"pace": {"percent": [NUMBER, 100]},
	"push": {"ahead": [REAL, 0.0], "up": [REAL, 0.0]},
	"heal": {"hp": [NUMBER, 0], "mp": [NUMBER, 0]},
	"raise": {"attribute": [ATTRIBUTE, REQUIRED], "by": [NUMBER, 1]},
	"equip": {"item": [ITEM, REQUIRED]},
	"take_off": {"item": [ITEM, REQUIRED]},
	"afflict": {"ailment": [AILMENT, REQUIRED], "seconds": [REAL, 60.0], "strength": [NUMBER, 1]},
	"cure": {"ailment": [AILMENT, REQUIRED]},
	"shop": {"shop": [NAME, REQUIRED]},
	"if": {"if": [CONDITIONS_LIST, REQUIRED], "then": [STEPS_LIST, []], "else": [STEPS_LIST, []]},
	"run": {"steps": [NAME, REQUIRED]},
	"stop": {},
}

## "is" of a condition. Each may also say "not": true.
const CONDITIONS := {
	"marked": {"name": [NAME, REQUIRED], "at_least": [NUMBER, 1]},
	"has": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"wears": {"item": [ITEM, REQUIRED]},
	"flag": {"flag": [NUMBER, REQUIRED]},
	"in_area": {"area": [AREA, REQUIRED]},
	"alive": {"creature": [CREATURE, REQUIRED]},
	"quest": {"quest": [NAME, REQUIRED], "stage": [NAME, ""]},
	"setting": {"setting": [NAME, REQUIRED], "value": [NUMBER, 1]},
	"attribute": {"attribute": [ATTRIBUTE, REQUIRED], "at_least": [NUMBER, REQUIRED]},
	"ailment": {"ailment": [AILMENT, REQUIRED], "at_least": [NUMBER, 1]},
	"hp_below": {"percent": [NUMBER, REQUIRED]},
	"has_mp": {"at_least": [NUMBER, REQUIRED]},
	"on_ground": {},
	"chance": {"percent": [NUMBER, REQUIRED]},
}

const DEEDS: Array[String] = ["stand", "walk", "wander", "follow"]
const FIGHTING: Array[String] = ["never", "when_hurt", "when_near"]
const AILMENTS: Array[String] = ["poison", "paralysis", "darkness", "slowness", "curse", "torch", "creatures_halted", "fire_ward", "poison_ward",
	"attack_boost", "light", "acid_ward", "unsealed"]
## The kinds of fields that are one of some words
const ONE_OF := {DOES: DEEDS, FIGHTS: FIGHTING, AILMENT: AILMENTS}
## Of the entries for one creature the first whose conditions hold says what it does; with none it is as the game has it.
const PERSON := {"creature": [CREATURE, REQUIRED], "area": [AREA, ""], "if": [CONDITIONS_LIST, []], "does": [DOES, "stand"], "path": [PLACES, []], "reach": [NUMBER, 4000],
		"fights": [FIGHTS, "never"], "safe": [YES, false]}
const SHOP := {"title": [TEXT, "Shop"], "text": [WORDS, ""], "pays_with": [ITEM, 266], "sells": [GOODS_LIST, []], "buys": [GOODS_LIST, []]}
## Where the mod's own music is heard
const MUSIC := {"area": [AREA, ""], "file": [FILE, ""], "if": [CONDITIONS_LIST, []], "loudness": [NUMBER, 100], "fade": [REAL, 2.0]}
