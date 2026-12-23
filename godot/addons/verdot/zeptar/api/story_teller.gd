## Tells a mod's story.json (story_file.gd): when an event of it happens, its steps are done one after another. The marks, what has
## happened once and what the shops have sold are in the mod's `save.story`, where its scripts may read and change them.
extends ZeptarModBehavior

const People := preload("story_people.gd")
const StoryFile := preload("story_file.gd")
const Words := preload("story_words.gd")

const NEAR_EVERY := 0.1 # seconds between two looks at where the player is
const MOST_CARRIED := 99
const DEEPEST := 100 # lists of steps that wait for another to end
const MOST_STEPS := 10000 # at one time, without a wait or a page: a story that runs itself for ever is stopped

var _file: StoryFile
var _people := People.new()
var _near := {}  # event's place -> true, while the player is there
var _busy := {}  # event's place -> true, while its steps are done
var _until_look := 0.0
var _fresh := false # a game was begun or loaded, and no frame has been since
var _steps_now := 0


## What an event is about, for the steps that do not say which creature or object
class About:
	var creature: ZeptarCreature
	var object: ZeptarObject
	var speaker := ""


func set_file(file: StoryFile) -> void:
	_file = file


# ---- What happens ----

func on_loaded() -> void:
	_near.clear()
	_busy.clear()
	_people.forget()
	_fresh = true


func on_frame(seconds: float) -> void:
	_steps_now = 0
	if _fresh:
		_fresh = false
		if not _story().get("begun", false):
			_story().begun = true
			_happens("game_begun", About.new(), func(_event: Dictionary) -> bool: return true)
	_until_look -= seconds
	if _until_look <= 0.0:
		_until_look = NEAR_EVERY
		_look_near()


func on_area_entered(_area: int) -> void:
	_near.clear()
	_happens("area_entered", About.new(), func(_event: Dictionary) -> bool: return true)


func on_creature_used(talk: ZeptarTalk) -> void:
	if _happens("creature_used", _about_creature(talk.creature), func(event: Dictionary) -> bool:
			return _is_creature(talk.creature, event.creature)):
		talk.game_talks = false


func on_creature_choosing(creature: ZeptarCreature) -> void:
	var person := _person(creature)
	if not person.is_empty():
		_people.choose(creature, person, person.path.map(_place))


func on_creature_hurt(hit: ZeptarHit) -> void:
	var person := _person(hit.creature)
	if person.is_empty():
		return
	if person.safe:
		hit.damage = 0
	_people.hurt(hit.creature)


# What "people" says of it now, {} when it is not one of them
func _person(creature: ZeptarCreature) -> Dictionary:
	for person: Dictionary in _file.people:
		if _is_creature(creature, person.creature) and _all_hold(person["if"]):
			return person
	return {}


func on_creature_killed(creature: ZeptarCreature) -> void:
	_happens("creature_killed", _about_creature(creature), func(event: Dictionary) -> bool: return _is_creature(creature, event.creature))


func on_object_used(object: ZeptarObject) -> void:
	var about := About.new()
	about.object = object
	_happens("object_used", about, func(event: Dictionary) -> bool:
			return object.place == event.object if event.object is int else object.id == _named(event.object))


func on_item_used(use: ZeptarUse) -> void:
	_happens("item_used", About.new(), func(event: Dictionary) -> bool:
			if not _is_item(use.item, event.item):
				return false
			use.used_up = event.used_up
			return true)


func on_item_picked_up(item: int) -> void:
	_happens("item_picked_up", About.new(), func(event: Dictionary) -> bool: return _is_item(item, event.item))


func on_key_pressed(key: String) -> void:
	_happens("key_pressed", About.new(), func(event: Dictionary) -> bool: return event.key == key)


# Begins the steps of the events that this is, whose conditions hold now. False: there is none
func _happens(what: String, about: About, is_it: Callable) -> bool:
	var chosen: Array[int] = []
	for i in _file.events.size():
		var event := _file.events[i]
		if event.get("when") != what or not _may_happen(i) or not _all_hold(event["if"]) or not is_it.call(event):
			continue
		chosen.append(i)
		if Words.EVENTS[what].one:
			break
	for i in chosen: # (each only now, so that what one does cannot change whether another happens)
		_tell(i, about)
	return not chosen.is_empty()


func _may_happen(i: int) -> bool:
	var event := _file.events[i]
	return not _busy.has(i) and not (event.once and _story().once.has(_once_key(i))) and _is_area(event.area)


func _tell(i: int, about: About) -> void:
	var event := _file.events[i]
	if event.once:
		_story().once[_once_key(i)] = true
	_busy[i] = true
	await _run(event.do, about)
	_busy.erase(i)


# (a name of its own lets a new version of the mod put events before it)
func _once_key(i: int) -> String:
	return _file.events[i].id if _file.events[i].id != "" else str(i)


func _look_near() -> void:
	for i in _file.events.size():
		var event := _file.events[i]
		if event.get("when") != "came_near" or not _is_area(event.area):
			continue
		var is_near: bool = player.position.distance_to(_place(event.position)) * 1000.0 <= event.reach
		if is_near and not _near.has(i) and _may_happen(i) and _all_hold(event["if"]):
			_near[i] = true
			_tell(i, About.new())
		elif not is_near:
			_near.erase(i)


# ---- The steps ----

# Does them one after another. A step may give the steps to do next (an "if" those of its side): they wait on a list here, not
# in calls within calls, so that a talk may come back to its first question as often as the player likes.
func _run(steps: Array, about: About) -> void:
	var waiting := [[steps, 0]] # [steps, the next one's place], the last first
	while not waiting.is_empty():
		var now: Array = waiting.back()
		if now[1] >= now[0].size():
			waiting.pop_back()
			continue
		var step: Dictionary = now[0][now[1]]
		now[1] += 1
		if now[1] == now[0].size():
			waiting.pop_back()
		_steps_now += 1
		if _steps_now > MOST_STEPS or waiting.size() > DEEPEST:
			game.log("%s: story.json: its steps go round for ever, so they are stopped" % mod_id)
			return
		if step.do == "stop":
			return
		var inner: Variant = await call("_do_" + step.do, step, about)
		if inner is Array:
			waiting.append([inner, 0])


func _do_say(step: Dictionary, about: About) -> void:
	await game.choose(_title(step.title, about), _filled(step.text))


func _do_ask(step: Dictionary, about: About) -> Array:
	var offered: Array = step.choices.filter(func(choice: Dictionary) -> bool: return _all_hold(choice["if"]))
	var taken: int = await game.choose(_title(step.title, about), _filled(step.text),
			offered.map(func(choice: Dictionary) -> String: return _filled(choice.text)))
	return offered[taken].do if taken >= 0 and taken < offered.size() else []


func _do_notice(step: Dictionary, _about: About) -> void:
	game.notice(_filled(step.text))


func _do_show_text(step: Dictionary, _about: About) -> void:
	show_text(step.name, _filled(step.text), Vector2(step.across, step.down))


func _do_give(step: Dictionary, _about: About) -> void:
	if _knows_item(step.item):
		game.give(_thing(step.item), clampi(step.count, 1, MOST_CARRIED))


func _do_take(step: Dictionary, _about: About) -> void:
	if _knows_item(step.item):
		game.take(_thing(step.item), clampi(step.count, 1, maxi(game.count_of(_thing(step.item)), 1)))


func _do_mark(step: Dictionary, _about: About) -> void:
	_story().marks[step.name] = step.to


func _do_add(step: Dictionary, _about: About) -> void:
	_story().marks[step.name] = _mark(step.name) + step.by


func _do_flag(step: Dictionary, _about: About) -> void:
	game.set_flag(step.flag, step.on)


func _do_warp(step: Dictionary, _about: About) -> void:
	if step.position.is_empty():
		game.enter(_thing(step.area))
	else:
		game.warp(_thing(step.area), _place(step.position), step.heading * 360.0 / 4096.0)
	await game.wait(0.5) # (the player is there when the next step is done)


func _do_sound(step: Dictionary, _about: About) -> void:
	game.play_sound(step.sound, step.volume)


func _do_wait(step: Dictionary, _about: About) -> void:
	await game.wait(maxf(step.seconds, 0.0))


func _do_open(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.open()


func _do_remove(step: Dictionary, about: About) -> void:
	var object := _object(step.object, about)
	if object != null:
		object.remove()


func _do_spawn(step: Dictionary, _about: About) -> void:
	game.spawn(_thing(step.creature))


func _do_face_player(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		var to := player.position - creature.position
		creature.facing = rad_to_deg(atan2(to.x, to.z))


func _do_walk(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	var to := _place(step.position)
	var left: float = step.seconds
	while creature != null and creature.alive and left > 0.0:
		var way := to - creature.position
		if Vector2(way.x, way.z).length() < 0.5:
			break
		if creature.action < 0:
			creature.walk_to(to)
		await game.wait(0.1)
		left -= 0.1


func _do_hurt(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		creature.hurt(step.by)


func _do_kill(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		creature.kill()


func _do_hurt_player(step: Dictionary, _about: About) -> void:
	player.hurt(step.by)


func _do_heal(step: Dictionary, _about: About) -> void:
	player.heal(step.hp)
	player.restore_mp(step.mp)


func _do_raise(step: Dictionary, _about: About) -> void:
	var which := _attribute(step.attribute)
	if which >= 0:
		player.raise(which, step.by)


func _do_if(step: Dictionary, _about: About) -> Array:
	return step.then if _all_hold(step["if"]) else step["else"]


func _do_run(step: Dictionary, _about: About) -> Array:
	return _file.lists.get(step.steps, [])


# ---- Shops ----

func _do_shop(step: Dictionary, about: About) -> void:
	var shop: Dictionary = _file.shops.get(step.shop, {})
	if shop.is_empty() or not _knows_item(shop.pays_with):
		return
	var title := _title(shop.title, about)
	while true:
		var lines := PackedStringArray()
		var deals: Array[Callable] = []
		for goods: Dictionary in shop.sells:
			if _knows_item(goods.item) and _all_hold(goods["if"]) and _left_of(step.shop, goods) != 0:
				lines.append("%s   %d" % [game.item_name(_thing(goods.item)), goods.price])
				deals.append(_sell_to_player.bind(step.shop, shop, goods, title))
		for goods: Dictionary in shop.buys:
			if _knows_item(goods.item) and _all_hold(goods["if"]) and game.count_of(_thing(goods.item)) > 0:
				lines.append("Sell %s   %d" % [game.item_name(_thing(goods.item)), goods.price])
				deals.append(_buy_from_player.bind(shop, goods, title))
		lines.append("Leave")
		var words := "%s\n\n%s" % [_filled(shop.text), _money(shop)]
		var taken: int = await game.choose(title, words.strip_edges(), lines)
		if taken < 0 or taken >= deals.size():
			return
		await deals[taken].call()


func _sell_to_player(called: String, shop: Dictionary, goods: Dictionary, title: String) -> void:
	var item: Variant = _thing(goods.item)
	if game.count_of(item) >= MOST_CARRIED:
		await game.choose(title, "You cannot carry more of these.")
		return
	if game.count_of(_thing(shop.pays_with)) < goods.price:
		await game.choose(title, "That costs %d. %s" % [goods.price, _money(shop)])
		return
	if await game.choose(title, "%s for %d? %s" % [game.item_name(item), goods.price, _money(shop)], ["Buy", "Do Not Buy"]) != 0:
		return
	if goods.price > 0 and not game.take(_thing(shop.pays_with), goods.price):
		return
	game.give(item)
	var sold: Dictionary = _story().sold
	sold[_goods_key(called, goods)] = sold.get(_goods_key(called, goods), 0) + 1


func _buy_from_player(shop: Dictionary, goods: Dictionary, title: String) -> void:
	var item: Variant = _thing(goods.item)
	if game.count_of(_thing(shop.pays_with)) + goods.price > MOST_CARRIED:
		await game.choose(title, "You cannot carry more %s." % game.item_name(_thing(shop.pays_with)))
		return
	if await game.choose(title, "Sell %s for %d? %s" % [game.item_name(item), goods.price, _money(shop)], ["Sell", "Keep"]) == 0 \
			and game.take(item):
		if goods.price > 0:
			game.give(_thing(shop.pays_with), goods.price)


func _money(shop: Dictionary) -> String:
	return "You have %d %s." % [game.count_of(_thing(shop.pays_with)), game.item_name(_thing(shop.pays_with))]


func _left_of(called: String, goods: Dictionary) -> int:
	return -1 if goods.stock < 0 else maxi(goods.stock - _story().sold.get(_goods_key(called, goods), 0), 0)


static func _goods_key(called: String, goods: Dictionary) -> String:
	return "%s:%s" % [called, goods.item]


# ---- The conditions ----

func _all_hold(conditions: Array) -> bool:
	return conditions.all(func(one: Dictionary) -> bool: return call("_is_" + one["is"], one) != one["not"])


func _is_marked(one: Dictionary) -> bool:
	return _mark(one.name) >= one.at_least


func _is_has(one: Dictionary) -> bool:
	return _knows_item(one.item) and game.count_of(_thing(one.item)) >= one.count


func _is_wears(one: Dictionary) -> bool:
	return player.worn().any(func(item: int) -> bool: return _is_item(item, one.item))


func _is_flag(one: Dictionary) -> bool:
	return game.flag(one.flag)


func _is_in_area(one: Dictionary) -> bool:
	return _is_area(one.area)


func _is_alive(one: Dictionary) -> bool:
	var creature := _creature(one.creature, About.new())
	return creature != null and creature.alive


func _is_setting(one: Dictionary) -> bool:
	return setting(one.setting) == one.value


func _is_attribute(one: Dictionary) -> bool:
	var which := _attribute(one.attribute)
	return which >= 0 and player.attribute(which) >= one.at_least


func _is_hp_below(one: Dictionary) -> bool:
	return player.hp * 100 < player.max_hp * one.percent


func _is_chance(one: Dictionary) -> bool:
	return randi_range(1, 100) <= one.percent


# ---- The things a story names ----

# (asked for each time: the dictionary is another after a load)
func _story() -> Dictionary:
	var story: Dictionary = save.get_or_add("story", {})
	for part: String in ["marks", "once", "sold"]:
		if not story.has(part):
			story[part] = {}
	return story


func _mark(name: String) -> int:
	return int(_story().marks.get(name, 0))


# "guard" is the mod's own "my-mod/guard"; a number stays one
func _named(name: String) -> String:
	return name if "/" in name or name == "" else "%s/%s" % [mod_id, name]


func _thing(given: Variant) -> Variant:
	return _named(given) if given is String else given


func _is_item(item: int, given: Variant) -> bool:
	return item == given if given is int else game.item_key(item) == _named(given)


func _knows_item(given: Variant) -> bool:
	return given is int or game.item_number(_named(given)) >= 0


func _is_area(given: Variant) -> bool:
	if given is String:
		return given == "" or game.area_number(_named(given)) == game.area()
	return given == game.area()


func _is_creature(creature: ZeptarCreature, given: Variant) -> bool:
	return creature.place == given if given is int else _named(given) in [creature.id, creature.type_key]


func _about_creature(creature: ZeptarCreature) -> About:
	var about := About.new()
	about.creature = creature
	about.speaker = creature.name
	return about


# The one named, in play; "": the one it is about. Null when there is none
func _creature(given: Variant, about: About) -> ZeptarCreature:
	if given is String and given == "":
		return about.creature
	for creature in game.creatures():
		if _is_creature(creature, given):
			return creature
	return null


func _object(given: Variant, about: About) -> ZeptarObject:
	var object := about.object if given is String and given == "" else game.object(_thing(given))
	return object if object != null and object.here else null


static func _attribute(name: String) -> int:
	return ZeptarPlayer.Attribute.get(name.to_upper(), -1)


static func _place(at: Array) -> Vector3:
	return Vector3(at[0], -at[1], -at[2]) / 1000.0


func _title(given: String, about: About) -> String:
	if given != "":
		return _filled(given)
	return about.speaker if about.speaker != "" else game.area_name(game.area())


# "{rats} rats" with the mark's number
func _filled(text: String) -> String:
	if not "{" in text:
		return text
	var out := text
	for name: String in _story().marks:
		out = out.replace("{%s}" % name, str(_mark(name)))
	return out
