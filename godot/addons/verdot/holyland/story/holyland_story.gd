## The mod's story as the Inspector shows it; its story.json is what the game reads (Holyland's docs/port/MOD_STORIES.md)
@tool
class_name HolylandStory
extends "../../story/editing/story_whole.gd"

## What happens. Of those about using a creature, an object, an item or a key, the first whose conditions hold happens, so put what
## is said later under what is said first.
@export var events: Array[HolylandStoryEvent] = []
## Steps with names, which several events can run
@export var steps: Array[HolylandStorySteps] = []
@export var shops: Array[HolylandStoryShop] = []
## The mod's own music. The first whose conditions hold is heard; where none is, the game's own.
@export var music: Array[HolylandStoryMusic] = []
## What there is to do, for the journal
@export var quests: Array[HolylandStoryQuest] = []
## Creatures of the mod's that think: they stand, walk a path, wander or follow the player. Of those for one creature, the first whose
## conditions hold counts.
@export var people: Array[HolylandStoryPerson] = []


func _kit() -> Kit:
	return load("res://addons/verdot/holyland/story/kit.gd").new()
