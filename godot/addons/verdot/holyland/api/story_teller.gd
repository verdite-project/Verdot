## Tells a mod's story.json: hands what happens in the game to its story (story.gd)
extends HolylandModBehavior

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


func on_map_entered(_map: int) -> void:
	_story.entered("map_entered")


func on_enemy_used(talk: HolylandTalk) -> void:
	if not _story.happens_to("creature_used", talk.enemy).is_empty():
		talk.game_talks = false


func on_enemy_thinking(enemy: HolylandEnemy) -> void:
	var person := _story.person(enemy)
	if not person.is_empty() and not _story.leads(enemy):
		_people.choose(enemy, person, _story.path_of(person), person.reach / 100.0)


func on_enemy_hurting(hit: HolylandHit) -> void:
	var enemy := hit.target as HolylandEnemy
	var person := _story.person(enemy) if enemy != null else {}
	if person.is_empty():
		return
	if person.safe:
		hit.damage = 0
	_people.hurt(enemy)


func on_enemy_killed(enemy: HolylandEnemy) -> void:
	_story.happens_to("creature_killed", enemy)


func on_object_used(use: HolylandObjectUse) -> void:
	var event := _story.object_used(use.object)
	if not event.is_empty() and event.stays_shut:
		use.game_uses = false


func on_item_using(use: HolylandUse) -> void:
	var event := _story.happens_with("item_used", use.item)
	if not event.is_empty():
		use.used_up = event.used_up


func on_item_picked_up(item: String) -> void:
	_story.happens_with("item_picked_up", item)


func on_equipped(_slot: HolylandPlayer.Slot, item: String, _before: String) -> void:
	if item != "" and not _is_loading:
		_story.happens_with("put_on", item)


func on_magic_cast(magic: String) -> void:
	_story.magic_cast(magic)


func on_key_pressed(key: String) -> void:
	_story.key_pressed(key)
