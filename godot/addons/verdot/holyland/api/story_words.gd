## What a mod's story.json may say (Holyland's docs/port/MOD_STORIES.md): the events, steps, conditions, people and shops there are,
## each with its fields. The game reads the file by these tables, and Verdot's Inspector shows them. A new step is a line here and a
## function `_do_<its name>` in story.gd; a condition is a line and an `_is_<its name>`.
##
## The kinds of fields: ../../story/story_words.gd. Places are the game's centimetres, y down, and headings its degrees, as in the
## mod's maps/.
extends "../../story/story_words.gd"

const SCREEN := "screen"
const BANK := "bank"
const AILMENT := "ailment" # by name, "poison"
const ANY := -1 # of a map: whichever the player is in; of an object: the one the event is about

## "when" of an event. `one`: only the first whose conditions hold happens, so what someone says later stands under what they say first.
const EVENTS := {
	"game_begun": {"about": "", "one": false, "fields": {}},
	"map_entered": {"about": "map", "one": false, "fields": {}},
	"came_near": {"about": "map", "one": false, "fields": {"position": [PLACE, REQUIRED], "reach": [NUMBER, 200]}},
	"creature_used": {"about": "creature", "one": true, "fields": {"creature": [CREATURE, REQUIRED]}},
	"creature_killed": {"about": "creature", "one": false, "fields": {"creature": [CREATURE, REQUIRED]}},
	"object_used": {"about": "object", "one": true, "fields": {"object": [NUMBER, REQUIRED], "stays_shut": [YES, false]}},
	"item_used": {"about": "item", "one": true, "fields": {"item": [ITEM, REQUIRED], "used_up": [YES, false]}},
	"item_picked_up": {"about": "item", "one": false, "fields": {"item": [ITEM, REQUIRED]}},
	"put_on": {"about": "item", "one": false, "fields": {"item": [ITEM, REQUIRED]}},
	"magic_cast": {"about": "magic", "one": false, "fields": {"magic": [MAGIC, REQUIRED]}},
	"key_pressed": {"about": "", "one": true, "fields": {"key": [NAME, REQUIRED]}},
}
const EVERY_EVENT := {"map": [MAP, ANY], "once": [YES, false], "if": [CONDITIONS_LIST, []], "do": [STEPS_LIST, []]}

## "do" of a step. A creature or object left out is the one the event is about.
const STEPS := {
	"say": {"text": [WORDS, REQUIRED]},
	"ask": {"text": [WORDS, REQUIRED], "choices": [CHOICES_LIST, REQUIRED]},
	"notice": {"text": [TEXT, REQUIRED]},
	"show_text": {"name": [NAME, REQUIRED], "text": [TEXT, ""], "across": [REAL, 0.5], "down": [REAL, 0.15]},
	"give": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"take": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"gold": {"by": [NUMBER, REQUIRED]},
	"experience": {"by": [NUMBER, REQUIRED]},
	"teach": {"magic": [MAGIC, REQUIRED]},
	"cast": {"magic": [MAGIC, REQUIRED]},
	"raise": {"attribute": [ATTRIBUTE, REQUIRED], "by": [NUMBER, 1]},
	"heal": {"hp": [NUMBER, 0], "mp": [NUMBER, 0]},
	"hurt_player": {"by": [NUMBER, REQUIRED]},
	"equip": {"item": [ITEM, REQUIRED]},
	"take_off": {"item": [ITEM, REQUIRED]},
	"afflict": {"ailment": [AILMENT, REQUIRED], "seconds": [REAL, 60.0]},
	"cure": {"ailment": [AILMENT, REQUIRED]},
	"spend_mp": {"by": [NUMBER, REQUIRED]},
	"pace": {"percent": [NUMBER, 100]},
	"push": {"ahead": [REAL, 0.0], "up": [REAL, 0.0]},
	"mark": {"name": [NAME, REQUIRED], "to": [NUMBER, 1]},
	"add": {"name": [NAME, REQUIRED], "by": [NUMBER, 1]},
	"flag": {"flag": [NUMBER, REQUIRED], "to": [NUMBER, 1]},
	"value": {"value": [NUMBER, REQUIRED], "to": [NUMBER, 1]},
	"map_flag": {"flag": [NUMBER, REQUIRED], "to": [NUMBER, 1], "map": [MAP, ANY]},
	"warp": {"map": [MAP, REQUIRED], "position": [PLACE, []], "heading": [HEADING, 0]},
	"sound": {"sound": [NUMBER, REQUIRED], "bank": [BANK, "common"], "volume": [NUMBER, 100]},
	"music": {"music": [NUMBER, REQUIRED]},
	"wait": {"seconds": [REAL, REQUIRED]},
	"signal": {"object": [NUMBER, ANY], "on": [YES, true]},
	"move": {"object": [NUMBER, ANY], "position": [PLACE, REQUIRED], "seconds": [REAL, 0.0]},
	"show": {"object": [NUMBER, ANY], "shown": [YES, true]},
	"shatter": {"object": [NUMBER, ANY]},
	"run_script": {"script": [NUMBER, REQUIRED]},
	"spawn": {"enemy": [NUMBER, REQUIRED], "position": [PLACE, []]},
	"face_player": {"creature": [CREATURE, ""]},
	"walk": {"creature": [CREATURE, ""], "position": [PLACE, REQUIRED], "seconds": [REAL, 10.0]},
	"hurt": {"creature": [CREATURE, ""], "by": [NUMBER, REQUIRED]},
	"kill": {"creature": [CREATURE, ""]},
	"shop": {"shop": [NAME, REQUIRED]},
	"screen": {"screen": [SCREEN, REQUIRED], "trader": [NUMBER, 0]},
	"if": {"if": [CONDITIONS_LIST, REQUIRED], "then": [STEPS_LIST, []], "else": [STEPS_LIST, []]},
	"run": {"steps": [NAME, REQUIRED]},
	"stop": {},
}

## "is" of a condition. Each may also say "not": true.
const CONDITIONS := {
	"marked": {"name": [NAME, REQUIRED], "at_least": [NUMBER, 1]},
	"has": {"item": [ITEM, REQUIRED], "count": [NUMBER, 1]},
	"has_gold": {"at_least": [NUMBER, REQUIRED]},
	"wears": {"item": [ITEM, REQUIRED]},
	"flag": {"flag": [NUMBER, REQUIRED], "at_least": [NUMBER, 1]},
	"value": {"value": [NUMBER, REQUIRED], "at_least": [NUMBER, 1]},
	"map_flag": {"flag": [NUMBER, REQUIRED], "at_least": [NUMBER, 1], "map": [MAP, ANY]},
	"in_map": {"map": [MAP, REQUIRED]},
	"open": {"object": [NUMBER, REQUIRED]},
	"alive": {"creature": [CREATURE, REQUIRED]},
	"quest": {"quest": [NAME, REQUIRED], "stage": [NAME, ""]},
	"setting": {"setting": [NAME, REQUIRED], "value": [NUMBER, 1]},
	"level": {"at_least": [NUMBER, REQUIRED]},
	"attribute": {"attribute": [ATTRIBUTE, REQUIRED], "at_least": [NUMBER, REQUIRED]},
	"ailment": {"ailment": [AILMENT, REQUIRED]},
	"hp_below": {"percent": [NUMBER, REQUIRED]},
	"has_mp": {"at_least": [NUMBER, REQUIRED]},
	"on_ground": {},
	"chance": {"percent": [NUMBER, REQUIRED]},
}

const DEEDS: Array[String] = ["stand", "walk", "wander", "follow"]
const FIGHTING: Array[String] = ["never", "when_hurt", "when_near"]
const ATTRIBUTES: Array[String] = ["hp", "mp", "strength", "magic"]
const SCREENS: Array[String] = ["trade", "smith", "save"]
const BANKS: Array[String] = ["common", "map", "menu"]
const AILMENTS: Array[String] = ["poison", "paralysis", "darkness", "curse", "slowness", "magic_seal"]
## The kinds of fields that are one of some words
const ONE_OF := {DOES: DEEDS, FIGHTS: FIGHTING, ATTRIBUTE: ATTRIBUTES, SCREEN: SCREENS, BANK: BANKS, AILMENT: AILMENTS}
## Creatures of the mod's own kinds that think ("thinks" in content.json). Of the entries for one the first whose conditions hold says
## what it does; with none it is as its script has it, or stands.
const PERSON := {"creature": [CREATURE, REQUIRED], "map": [MAP, ANY], "if": [CONDITIONS_LIST, []], "does": [DOES, "stand"], "path": [PLACES, []],
		"reach": [NUMBER, 400], "fights": [FIGHTS, "never"], "safe": [YES, false]}
## pays_with: an item in place of gold
const SHOP := {"text": [WORDS, ""], "pays_with": [ITEM, ""], "sells": [GOODS_LIST, []], "buys": [GOODS_LIST, []]}
## Where the mod's own music is heard
const MUSIC := {"map": [MAP, ANY], "file": [FILE, ""], "if": [CONDITIONS_LIST, []], "loudness": [NUMBER, 100], "fade": [REAL, 2.0]}
