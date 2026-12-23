## The mod's story as the Inspector shows it; its story.json is what the game reads (Zeptar's docs/MODS.md "A story without code")
@tool
class_name ZeptarStory
extends "../../story/editing/story_whole.gd"

## What happens. Of those about using a creature, an object, an item or a key, the first whose conditions hold happens, so put what
## is said later under what is said first.
@export var events: Array[ZeptarStoryEvent] = []
## Steps with names, which several events can run
@export var steps: Array[ZeptarStorySteps] = []
@export var shops: Array[ZeptarStoryShop] = []
## The mod's own music. The first whose conditions hold is heard; where none is, the game's own.
@export var music: Array[ZeptarStoryMusic] = []
## What there is to do, for the journal
@export var quests: Array[ZeptarStoryQuest] = []
## Creatures that stand, walk a path, wander or follow the player. Of those for one creature, the first whose conditions hold counts.
@export var people: Array[ZeptarStoryPerson] = []


func _kit() -> Kit:
	return load("res://addons/verdot/zeptar/story/kit.gd").new()
