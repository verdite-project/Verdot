## What the stories of all games' mods have in common: the kinds a field of a story.json can be. Each game's api/story_words.gd extends
## this with the events, steps, conditions, people and shops there are, which its game and Verdot's Inspector go by.
##
## A field is [what it is, what it is when left out]; REQUIRED: it may not be. A game may have kinds of its own, which are one of the
## words its ONE_OF says.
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
const MAP := "map"             # a number
const CREATURE := "creature"   # its number in the area, or the name of a mod's, or of a mod's kind
const OBJECT := "object"
const MAGIC := "magic"
const PLACES := "places"       # a list of them
const DOES := "does"
const FIGHTS := "fights"
const FILE := "file"           # a sound in the mod's folder, "sounds/bell.ogg"
const PICTURE := "picture"     # one too, "ui/heart.png"
const PLACE := "place"         # [x, y, z] in the game's units, as in the mod's other files
const HEADING := "heading"     # in the game's units too
const ATTRIBUTE := "attribute" # by name, "strength"
const STEPS_LIST := "steps"
const CONDITIONS_LIST := "conditions"
const CHOICES_LIST := "choices"
const GOODS_LIST := "goods"
const STAGES_LIST := "stages"

## Steps that are the same in every game. loudness: percent of what the file has.
## play: a sound of the mod's own, from a place or everywhere. play_music: the mod's own music until another, or with no file to what "music" says
## film: the picture is seen from a place, and the player is held and unhurt, until film_end; seconds: how long the camera takes to get there
## picture: kept on the screen by that name until one without a file, or a load. hud: the game's own, gone or there again
## the_end: the game is over: its ending and the title, or the title alone
const SHARED_STEPS := {
	"play": {"file": [FILE, REQUIRED], "loudness": [NUMBER, 100], "position": [PLACE, []], "reach": [REAL, 0.0]},
	"play_music": {"file": [FILE, ""], "loudness": [NUMBER, 100], "fade": [REAL, 2.0]},
	"film": {"position": [PLACE, REQUIRED], "looks_at": [PLACE, REQUIRED], "seconds": [REAL, 0.0]},
	"film_end": {},
	"picture": {"name": [NAME, REQUIRED], "file": [PICTURE, ""], "across": [REAL, 0.5], "down": [REAL, 0.5], "height": [REAL, 0.2]},
	"hud": {"shown": [YES, true]},
	"the_end": {"ending": [YES, true]},
	"quest": {"quest": [NAME, REQUIRED], "stage": [NAME, REQUIRED]},
	"journal": {},
}
## What the player has to do, as the journal says it. It is begun, gone on with and ended by the step "quest", which says the stage.
const QUEST := {"title": [TEXT, REQUIRED], "stages": [STAGES_LIST, []]}
## ends: with this stage the quest is over
const STAGE := {"stage": [NAME, REQUIRED], "text": [WORDS, REQUIRED], "ends": [YES, false]}
const CHOICE := {"text": [TEXT, REQUIRED], "if": [CONDITIONS_LIST, []], "do": [STEPS_LIST, []]}
## stock: how many there are in the whole game; -1: no end of them
const GOODS := {"item": [ITEM, REQUIRED], "price": [NUMBER, REQUIRED], "stock": [NUMBER, -1], "if": [CONDITIONS_LIST, []]}


## All the steps of a game's story_words.gd
static func steps_of(words: GDScript) -> Dictionary:
	return words.STEPS.merged(SHARED_STEPS)
