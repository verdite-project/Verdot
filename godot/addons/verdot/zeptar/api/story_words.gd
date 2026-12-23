## What a mod's story.json may say (Zeptar's docs/MODS.md "A story without code"): the events, steps, conditions and shops there
## are, each with its fields. The game reads the file by these tables, and Verdot's Inspector shows them. A new step is a line
## here and a function `_do_<its name>` in story_teller.gd; a condition is a line and an `_is_<its name>`.
##
## A field is [what it is, what it is when left out]; REQUIRED: it may not be.
extends RefCounted

const REQUIRED := "\n"

# What a field is
const TEXT := "text"           # a line
const WORDS := "words"         # several lines
const NAME := "name"           # what the story calls a mark, a list of steps, a shop, a text on the screen
const NUMBER := "number"
const REAL := "real"
const YES := "yes"             # true or false
const ITEM := "item"           # a number, or the name of a mod's
const AREA := "area"
const CREATURE := "creature"   # its number in the area, or the name of a mod's, or of a mod's kind
const OBJECT := "object"
const MAGIC := "magic"
const PLACES := "places"       # a list of them
const DOES := "does"           # one of DEEDS
const FIGHTS := "fights"       # one of FIGHTING
const PLACE := "place"         # [x, y, z] in the game's units, as in the mod's other files
const HEADING := "heading"     # 4096 to a turn, as there
const ATTRIBUTE := "attribute" # by name, "strength"
const STEPS_LIST := "steps"
const CONDITIONS_LIST := "conditions"
const CHOICES_LIST := "choices"
const GOODS_LIST := "goods"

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
	"spawn": {"creature": [CREATURE, REQUIRED]},
	"face_player": {"creature": [CREATURE, ""]},
	"walk": {"creature": [CREATURE, ""], "position": [PLACE, REQUIRED], "seconds": [REAL, 10.0]},
	"hurt": {"creature": [CREATURE, ""], "by": [NUMBER, REQUIRED]},
	"kill": {"creature": [CREATURE, ""]},
	"hurt_player": {"by": [NUMBER, REQUIRED]},
	"heal": {"hp": [NUMBER, 0], "mp": [NUMBER, 0]},
	"raise": {"attribute": [ATTRIBUTE, REQUIRED], "by": [NUMBER, 1]},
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
	"setting": {"setting": [NAME, REQUIRED], "value": [NUMBER, 1]},
	"attribute": {"attribute": [ATTRIBUTE, REQUIRED], "at_least": [NUMBER, REQUIRED]},
	"hp_below": {"percent": [NUMBER, REQUIRED]},
	"chance": {"percent": [NUMBER, REQUIRED]},
}

const DEEDS: Array[String] = ["stand", "walk", "wander", "follow"]
const FIGHTING: Array[String] = ["never", "when_hurt", "when_near"]
## Of the entries for one creature the first whose conditions hold says what it does; with none it is as the game has it.
const PERSON := {"creature": [CREATURE, REQUIRED], "if": [CONDITIONS_LIST, []], "does": [DOES, "stand"], "path": [PLACES, []], "reach": [NUMBER, 4000],
		"fights": [FIGHTS, "never"], "safe": [YES, false]}
const CHOICE := {"text": [TEXT, REQUIRED], "if": [CONDITIONS_LIST, []], "do": [STEPS_LIST, []]}
const SHOP := {"title": [TEXT, "Shop"], "text": [WORDS, ""], "pays_with": [ITEM, 266], "sells": [GOODS_LIST, []], "buys": [GOODS_LIST, []]}
## stock: how many there are in the whole game; -1: no end of them
const GOODS := {"item": [ITEM, REQUIRED], "price": [NUMBER, REQUIRED], "stock": [NUMBER, -1], "if": [CONDITIONS_LIST, []]}
