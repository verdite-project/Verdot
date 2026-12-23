## Tells a mod's story.json: hands what happens in the game to its story (story.gd)
extends ZeptarModBehavior

const People := preload("story_people.gd")
const Story := preload("story.gd")
const StoryFile := preload("../../story/story_file.gd")
const Words := preload("story_words.gd")

var _story: Story
var _people := People.new()
var _is_loading := false # until the first frame: what is on then was put on before


## (once it has its game, player, save and mod)
func set_file(file: StoryFile) -> void:
	_story = Story.new(file, Words, self)


func on_loaded() -> void:
	_people.forget()
	_is_loading = true
	_story.loaded()


func on_frame(seconds: float) -> void:
	_is_loading = false
	_story.frame(seconds)


func on_area_entered(_area: int) -> void:
	_story.entered("area_entered")


func on_creature_used(talk: ZeptarTalk) -> void:
	if not _story.happens_to("creature_used", talk.creature).is_empty():
		talk.game_talks = false


func on_creature_choosing(creature: ZeptarCreature) -> void:
	var person := _story.person(creature)
	if not person.is_empty():
		_people.choose(creature, person, _story.path_of(person), person.reach / 1000.0)


func on_creature_hurt(hit: ZeptarHit) -> void:
	var person := _story.person(hit.creature)
	if person.is_empty():
		return
	if person.safe:
		hit.damage = 0
	_people.hurt(hit.creature)


func on_creature_killed(creature: ZeptarCreature) -> void:
	_story.happens_to("creature_killed", creature)


func on_object_used(object: ZeptarObject) -> void:
	_story.object_used(object)


func on_item_used(use: ZeptarUse) -> void:
	var event := _story.happens_with("item_used", use.item)
	if not event.is_empty():
		use.used_up = event.used_up


func on_item_picked_up(item: int) -> void:
	_story.happens_with("item_picked_up", item)


func on_equipped(slot: ZeptarPlayer.Slot, item: int, _before: int) -> void:
	if item >= 0 and not _is_loading and not slot in [ZeptarPlayer.Slot.RIGHT_RESERVE, ZeptarPlayer.Slot.LEFT_RESERVE]:
		_story.happens_with("put_on", item)


func on_key_pressed(key: String) -> void:
	_story.key_pressed(key)
