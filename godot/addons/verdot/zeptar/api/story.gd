## A mod's story.json in Shadow Tower: the steps and conditions only it has, and how its things are named, placed and paid
extends "../../story/story.gd"

const MILLIMETRES := 1000.0
const TURN := 4096.0


func object_used(object: ZeptarObject) -> void:
	var about := About.new()
	about.object = object
	happens("object_used", about, func(event: Dictionary) -> bool:
			return object.place == event.object if event.object is int else object.id == _named(event.object))


# ---- How things are here ----

func _is_here(of: Dictionary) -> bool:
	return _is_area(of.area)


func _is_area(given: Variant) -> bool:
	if given is String:
		return given == "" or game.area_number(_named(given)) == game.area()
	return given == game.area()


func _place(at: Array) -> Vector3:
	return Vector3(at[0], -at[1], -at[2]) / MILLIMETRES


func _metres(length: float) -> float:
	return length / MILLIMETRES


func _talk(title: String, text: String, choices: PackedStringArray = []) -> int:
	return await game.choose(title, text, choices)


func _title(of: Dictionary, about: About) -> String:
	var title := super(of, about)
	return title if title != "" else game.area_name(game.area())


func _speaker(creature: Object) -> String:
	return creature.name


func _creatures() -> Array:
	return game.creatures()


func _is_creature(creature: Object, given: Variant) -> bool:
	return creature.place == given if given is int else _named(given) in [creature.id, creature.type_key]


func _is_item(item: Variant, given: Variant) -> bool:
	return item == given if given is int else game.item_key(item) == _named(given)


func _knows_item(given: Variant) -> bool:
	return given is int or game.item_number(_named(given)) >= 0


func _item_title(given: Variant) -> String:
	return game.item_name(_thing(given))


func _object(given: Variant, about: About) -> ZeptarObject:
	var object: ZeptarObject = about.object if given is String and given == "" else game.object(_thing(given))
	return object if object != null and object.here else null


static func _attribute(name: String) -> int:
	return ZeptarPlayer.Attribute.get(name.to_upper(), -1)


func _ailment(name: String) -> int:
	return ZeptarPlayer.Ailment[name.to_upper()]


# ---- The steps ----

func _do_flag(step: Dictionary, _about: About) -> void:
	game.set_flag(step.flag, step.on)


func _do_warp(step: Dictionary, _about: About) -> void:
	if step.position.is_empty():
		game.enter(_thing(step.area))
	else:
		game.warp(_thing(step.area), _place(step.position), step.heading * 360.0 / TURN)
	await game.wait(0.5) # (the player is there when the next step is done)


func _do_sound(step: Dictionary, _about: About) -> void:
	game.play_sound(step.sound, step.volume)


func _do_open(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.open()


func _do_remove(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.remove()


func _do_move(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		await object.move_to(_place(step.position), step.seconds)


func _do_show(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.shown = step.shown


func _do_spawn(step: Dictionary, _about: About) -> void:
	game.spawn(_thing(step.creature), null if step.position.is_empty() else _place(step.position))


func _do_face_player(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		var to: Vector3 = player.position - creature.position
		creature.facing = rad_to_deg(atan2(to.x, to.z))


func _do_walk(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	var to := _place(step.position)
	var left: float = step.seconds
	while creature != null and creature.alive and left > 0.0:
		var way: Vector3 = to - creature.position
		if Vector2(way.x, way.z).length() < 0.5:
			break
		if creature.action < 0:
			creature.walk_to(to)
		await game.wait(0.1)
		left -= 0.1


func _do_kill(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		creature.kill()


func _do_raise(step: Dictionary, _about: About) -> void:
	var which := _attribute(step.attribute)
	if which >= 0:
		player.raise(which, step.by)


func _do_take_off(step: Dictionary, _about: About) -> void:
	for slot: ZeptarPlayer.Slot in ZeptarPlayer.Slot.values():
		var there: int = player.equipped(slot)
		if there >= 0 and _is_item(there, step.item):
			player.take_off(slot)


func _do_afflict(step: Dictionary, _about: About) -> void:
	player.afflict(_ailment(step.ailment), step.seconds, step.strength)


# ---- The conditions ----

func _is_flag(one: Dictionary) -> bool:
	return game.flag(one.flag)


func _is_in_area(one: Dictionary) -> bool:
	return _is_area(one.area)


func _is_attribute(one: Dictionary) -> bool:
	var which := _attribute(one.attribute)
	return which >= 0 and player.attribute(which) >= one.at_least
