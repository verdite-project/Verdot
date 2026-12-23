## A mod's story.json in King's Field IV: the steps and conditions only it has, and how its things are named, placed and paid
extends "../../story/story.gd"

const Words := preload("story_words.gd")
const CENTIMETRES := 100.0
const KIND := "kind " # "kind 107": any creature of one of the game's own kinds
const THERE := 0.5 # metres

signal _ticked  # a frame passed
signal _arrived # the player came to another map

var _led := {} # handle -> true, while a step walks it
var _clock := 0.0 # seconds of play


func object_used(object: HolylandObject) -> Dictionary:
	var about := About.new()
	about.object = object
	return happens("object_used", about, func(event: Dictionary) -> bool: return event.object == object.row)


func magic_cast(magic: String) -> void:
	happens("magic_cast", About.new(), func(event: Dictionary) -> bool: return magic == str(_thing(event.magic)))


## Whether a step has a creature walk now, so that nothing else tells it what to do
func leads(enemy: HolylandEnemy) -> bool:
	return _led.has(enemy.handle)


func loaded() -> void:
	super()
	_led.clear()


func frame(seconds: float) -> void:
	super(seconds)
	_clock += seconds
	_ticked.emit()


func entered(event: String) -> void:
	super(event)
	_arrived.emit()


# ---- How things are here ----

func _is_here(of: Dictionary) -> bool:
	return of.map == Words.ANY or of.map == game.map()


func _place(at: Array) -> Vector3:
	return Vector3(at[0], -at[1], -at[2]) / CENTIMETRES


func _metres(length: float) -> float:
	return length / CENTIMETRES


# (an empty line would begin another page)
func _paragraph() -> String:
	return "\n"


func _creatures() -> Array:
	return game.enemies()


func _is_creature(creature: Object, given: Variant) -> bool:
	if given is int:
		return creature.number == given
	if given.begins_with(KIND):
		return creature.kind_name == given.trim_prefix(KIND).get_slice(" ", 0)
	return creature.kind_name == _named(given)


func _is_item(item: Variant, given: Variant) -> bool:
	return item == str(_thing(given))


func _knows_item(given: Variant) -> bool:
	return game.most_of(_thing(given)) > 0


func _item_title(given: Variant) -> String:
	return game.item_title(_thing(given))


func _most_of(given: Variant) -> int:
	return game.most_of(_thing(given))


func _has_purse(shop: Dictionary) -> bool:
	return _is_gold(shop) or super(shop)


func _purse(shop: Dictionary) -> int:
	return player.gold if _is_gold(shop) else super(shop)


func _purse_title(shop: Dictionary) -> String:
	return "gold" if _is_gold(shop) else super(shop)


func _purse_room(shop: Dictionary) -> int:
	return HolylandPlayer.MOST_GOLD - player.gold if _is_gold(shop) else super(shop)


func _add_to_purse(shop: Dictionary, amount: int) -> void:
	if _is_gold(shop):
		player.gold += amount
	else:
		super(shop, amount)


static func _is_gold(shop: Dictionary) -> bool:
	return shop.pays_with is String and shop.pays_with == ""


func _object(given: int, about: About) -> HolylandObject:
	var object: HolylandObject = about.object if given == Words.ANY else game.object(given)
	return object if object != null and object.here else null


func _ailment(name: String) -> int:
	return HolylandPlayer.Ailment[name.to_upper()]


# ---- The steps ----

func _do_gold(step: Dictionary, _about: About) -> void:
	player.gold = clampi(player.gold + step.by, 0, HolylandPlayer.MOST_GOLD)


func _do_experience(step: Dictionary, _about: About) -> void:
	player.gain_experience(step.by)


func _do_take_off(step: Dictionary, _about: About) -> void:
	if _knows_item(step.item):
		player.take_off(_thing(step.item))


func _do_teach(step: Dictionary, _about: About) -> void:
	player.teach(_thing(step.magic))


func _do_cast(step: Dictionary, _about: About) -> void:
	player.launch(_thing(step.magic))


func _do_raise(step: Dictionary, _about: About) -> void:
	player.set("base_" + step.attribute, player.get("base_" + step.attribute) + step.by)


func _do_flag(step: Dictionary, _about: About) -> void:
	game.set_story_flag(step.flag, step.to)


func _do_value(step: Dictionary, _about: About) -> void:
	game.set_story_value(step.value, step.to)


func _do_map_flag(step: Dictionary, _about: About) -> void:
	game.set_map_flag(step.flag, step.to, step.map)


func _do_warp(step: Dictionary, _about: About) -> void:
	var goes_elsewhere: bool = step.map != game.map()
	var goes: bool = game.enter(step.map) if step.position.is_empty() else game.warp(step.map, _place(step.position), -step.heading)
	if goes and goes_elsewhere:
		await _arrived # (what comes next happens there)


# (not game.wait, which ends without a word when the player leaves the map: the steps after it still are to be done)
func _do_wait(step: Dictionary, _about: About) -> void:
	await _pause(step.seconds)


func _pause(seconds: float) -> void:
	var until := _clock + seconds
	while _clock < until:
		await _ticked


func _do_sound(step: Dictionary, _about: About) -> void:
	game.play_sound(step.sound, step.bank, step.volume)


func _do_music(step: Dictionary, _about: About) -> void:
	game.play_music(step.music)


func _do_signal(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.signal_it(step.on)


func _do_move(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		await object.move_to(_place(step.position), step.seconds)


func _do_show(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.shown = step.shown


func _do_shatter(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.shatter()


func _do_run_script(step: Dictionary, _about: About) -> void:
	game.run_script(step.script)


func _do_spawn(step: Dictionary, _about: About) -> void:
	game.spawn(step.enemy, null if step.position.is_empty() else _place(step.position))


func _do_screen(step: Dictionary, _about: About) -> void:
	match step.screen:
		"trade": game.open_trade(step.trader)
		"smith": game.open_smith()
		"save": game.open_save()


func _do_face_player(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if _can_be_told(creature, step):
		creature.face_player()


func _do_walk(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if not _can_be_told(creature, step):
		return
	var to := _place(step.position)
	var left: float = step.seconds
	_led[creature.handle] = true
	while creature.alive and left > 0.0:
		var way: Vector3 = to - creature.position
		if Vector2(way.x, way.z).length() < THERE:
			break
		creature.walk_to(to)
		await _pause(0.1)
		left -= 0.1
	_led.erase(creature.handle)


func _can_be_told(creature: Object, step: Dictionary) -> bool:
	if creature == null or not creature.alive:
		return false
	if not creature.takes_orders:
		game.log("%s: story.json: \"%s\" is for creatures whose kind thinks" % [mod_id, step.do])
	return creature.takes_orders


func _do_kill(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		creature.hp = 0


# ---- The conditions ----

func _is_has_gold(one: Dictionary) -> bool:
	return player.gold >= one.at_least


func _is_flag(one: Dictionary) -> bool:
	return game.story_flag(one.flag) >= one.at_least


func _is_value(one: Dictionary) -> bool:
	return game.story_value(one.value) >= one.at_least


func _is_map_flag(one: Dictionary) -> bool:
	return game.map_flag(one.flag, one.map) >= one.at_least


func _is_in_map(one: Dictionary) -> bool:
	return one.map == game.map()


func _is_open(one: Dictionary) -> bool:
	var object: HolylandObject = game.object(one.object)
	return object.here and object.open


func _is_level(one: Dictionary) -> bool:
	return player.level >= one.at_least


func _is_attribute(one: Dictionary) -> bool:
	return player.get("base_" + one.attribute) >= one.at_least
