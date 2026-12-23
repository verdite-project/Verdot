## A mod's story.json being told, whatever the game: when an event of it happens, its steps are done one after another. The marks, what
## has happened once and what the shops have sold are in the mod's `save.story`, where its scripts may read and change them.
##
## Each game's api/story.gd extends this with what is its own: a step is a function `_do_<its name>(step, about)`, a condition an
## `_is_<its name>(condition)`; and the functions under "The game's own" say how things are named, placed and paid there.
extends RefCounted

const Kinds := preload("story_words.gd")
const StoryFile := preload("story_file.gd")

const NEAR_EVERY := 0.1 # seconds between two looks at where the player is
const HEARD_WITHIN_M := 20.0
const MOST_CARRIED := 99
const DEEPEST := 100 # lists of steps that wait for another to end
const MOST_STEPS := 10000 # at one time, without a wait or a page: a story that runs itself for ever is stopped

var game: Object
var player: Object
var save: Dictionary
var mod_id := ""

var _file: StoryFile
var _words: GDScript
var _setting: Callable   # (key) -> int
var _show_text: Callable # (named, text, at)
var _show_picture: Callable # (named, file, at, height) -> bool
var _hide_picture: Callable # (named)
var _near := {}  # event's place -> true, while the player is there
var _busy := {}  # event's place -> true, while its steps are done
var _until_look := 0.0
var _fresh := false # a game was begun or loaded, and no frame has been since
var _steps_now := 0
var _music := "" # the file it has playing
var _music_fade := 0.0 # that one's, for its end too
var _life := 0 # another after each load: steps that waited over one are not gone on with


## What an event is about, for the steps that do not say which creature or object
class About:
	var creature: Object
	var object: Object
	var speaker := ""


## `teller`: the behaviour that tells it, a mod's as its scripts are
func _init(file: StoryFile, words: GDScript, teller: Object) -> void:
	_file = file
	_words = words
	game = teller.game
	player = teller.player
	save = teller.save
	mod_id = teller.mod_id
	_setting = Callable(teller, "setting")
	_show_text = Callable(teller, "show_text")
	_show_picture = Callable(teller, "show_picture")
	_hide_picture = Callable(teller, "hide_picture")


# ---- What happens ----

func loaded() -> void:
	_near.clear()
	_busy.clear()
	_music = ""
	_life += 1
	_fresh = true


func frame(seconds: float) -> void:
	_steps_now = 0
	if _fresh:
		_fresh = false
		if not _story().get("begun", false):
			_story().begun = true
			happens("game_begun")
	_until_look -= seconds
	if _until_look <= 0.0:
		_until_look = NEAR_EVERY
		_look_near()
		_look_at_music()


## The player came to another place: `event` is the game's word for it
func entered(event: String) -> void:
	_near.clear()
	happens(event)


## Begins the steps of the events that this is, whose conditions hold now. `is_it`, given one, says whether it is about this. The first
## of them, {} when there is none.
func happens(what: String, about := About.new(), is_it := Callable()) -> Dictionary:
	var chosen: Array[int] = []
	for i in _file.events.size():
		var event := _file.events[i]
		if event.get("when") != what or not _may_happen(i) or not _all_hold(event["if"]) or (is_it.is_valid() and not is_it.call(event)):
			continue
		chosen.append(i)
		if _words.EVENTS[what].one:
			break
	for i in chosen: # (each only now, so that what one does cannot change whether another happens)
		_tell(i, about)
	return _file.events[chosen[0]] if not chosen.is_empty() else {}


## The same for what happens to a creature
func happens_to(what: String, creature: Object) -> Dictionary:
	var about := About.new()
	about.creature = creature
	about.speaker = _speaker(creature)
	return happens(what, about, func(event: Dictionary) -> bool: return _is_creature(creature, event.creature))


## The same for what is done with an item, as scripts name it
func happens_with(what: String, item: Variant) -> Dictionary:
	return happens(what, About.new(), func(event: Dictionary) -> bool: return _is_item(item, event.item))


func key_pressed(key: String) -> void:
	happens("key_pressed", About.new(), func(event: Dictionary) -> bool: return event.key == key)


## What "people" says of a creature now, {} when it is not one of them
func person(creature: Object) -> Dictionary:
	for one: Dictionary in _file.people:
		if _is_creature(creature, one.creature) and _is_here(one) and _all_hold(one["if"]):
			return one
	return {}


func path_of(one: Dictionary) -> Array:
	return one.path.map(_place)


func _may_happen(i: int) -> bool:
	var event := _file.events[i]
	return not _busy.has(i) and not (event.once and _story().once.has(_once_key(i))) and _is_here(event)


func _tell(i: int, about: About) -> void:
	var event := _file.events[i]
	if event.once:
		_story().once[_once_key(i)] = true
	_busy[i] = true
	var life := _life
	await _run(event.do, about)
	if life == _life:
		_busy.erase(i)


# (a name of its own lets a new version of the mod put events before it)
func _once_key(i: int) -> String:
	return _file.events[i].id if _file.events[i].id != "" else str(i)


func _look_near() -> void:
	for i in _file.events.size():
		var event := _file.events[i]
		if event.get("when") != "came_near" or not _is_here(event):
			continue
		var is_near: bool = player.position.distance_to(_place(event.position)) <= _metres(event.reach)
		if is_near and not _near.has(i) and _may_happen(i) and _all_hold(event["if"]):
			_near[i] = true
			_tell(i, About.new())
		elif not is_near:
			_near.erase(i)


# ---- The game's own ----

# Whether the player is where an event happens, or someone of "people" is
func _is_here(_of: Dictionary) -> bool:
	return true


# A place of the file's in metres, as scripts have them
func _place(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])


func _metres(length: float) -> float:
	return length


# Words in the game's box, and what the player can answer: the place of the answer, -1 none. (One that waits, as those in its place do:
# Godot keeps an object for ever for each call of one that waits where it knew of one that does not.)
func _talk(_title: String, text: String, choices: PackedStringArray = []) -> int:
	return await game.choose(text, choices)


# What is between two paragraphs
func _paragraph() -> String:
	return "\n\n"


# Who speaks when a step does not say
func _speaker(_creature: Object) -> String:
	return ""


# Those in play
func _creatures() -> Array:
	return []


func _is_creature(_of: Object, _given: Variant) -> bool:
	return false


# An item as its mod's scripts name it, whether there is one that is `given`, and what it is called
func _is_item(_item: Variant, _given: Variant) -> bool:
	return false


func _knows_item(given: Variant) -> bool:
	return given is int


func _item_title(_given: Variant) -> String:
	return ""


# The number of one of the game's ailments by its name in the words
func _ailment(_name: String) -> int:
	return 0


# What the player pays with in a shop: whether there is such a thing, how much they have, what it is called, how much more they
# can have, and more or less of it
func _has_purse(shop: Dictionary) -> bool:
	return _knows_item(shop.pays_with)


func _purse(shop: Dictionary) -> int:
	return game.count_of(_thing(shop.pays_with))


func _purse_title(shop: Dictionary) -> String:
	return _item_title(shop.pays_with)


func _purse_room(shop: Dictionary) -> int:
	return MOST_CARRIED - _purse(shop)


func _add_to_purse(shop: Dictionary, amount: int) -> void:
	if amount > 0:
		game.give(_thing(shop.pays_with), amount)
	elif amount < 0:
		game.take(_thing(shop.pays_with), -amount)


# How many of an item the player can have
func _most_of(_given: Variant) -> int:
	return MOST_CARRIED


# ---- The steps ----

# Does them one after another. A step may give the steps to do next (an "if" those of its side): they wait on a list here, not
# in calls within calls, so that a talk may come back to its first question as often as the player likes.
func _run(steps: Array, about: About) -> void:
	var waiting := [[steps, 0]] # [steps, the next one's place], the last first
	var life := _life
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
		if life != _life:
			return
		if inner is Array:
			waiting.append([inner, 0])


func _do_say(step: Dictionary, about: About) -> void:
	await _talk(_title(step, about), _filled(step.text))


func _do_ask(step: Dictionary, about: About) -> Array:
	var offered: Array = step.choices.filter(func(choice: Dictionary) -> bool: return _all_hold(choice["if"]))
	var taken: int = await _talk(_title(step, about), _filled(step.text),
			offered.map(func(choice: Dictionary) -> String: return _filled(choice.text)))
	return offered[taken].do if taken >= 0 and taken < offered.size() else []


func _do_notice(step: Dictionary, _about: About) -> void:
	game.notice(_filled(step.text))


func _do_show_text(step: Dictionary, _about: About) -> void:
	_show_text.call(step.name, _filled(step.text), Vector2(step.across, step.down))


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


func _do_wait(step: Dictionary, _about: About) -> void:
	await game.wait(maxf(step.seconds, 0.0))


func _do_hurt(step: Dictionary, about: About) -> void:
	var creature := _creature(step.creature, about)
	if creature != null:
		creature.hurt(step.by)


func _do_hurt_player(step: Dictionary, _about: About) -> void:
	player.hurt(step.by)


func _do_heal(step: Dictionary, _about: About) -> void:
	player.heal(step.hp)
	player.restore_mp(step.mp)


func _do_spend_mp(step: Dictionary, _about: About) -> void:
	player.mp = maxi(player.mp - step.by, 0)


func _do_pace(step: Dictionary, _about: About) -> void:
	player.pace = step.percent / 100.0


func _do_equip(step: Dictionary, _about: About) -> void:
	if _knows_item(step.item):
		player.equip(_thing(step.item))


func _do_afflict(step: Dictionary, _about: About) -> void:
	player.afflict(_ailment(step.ailment), step.seconds)


func _do_cure(step: Dictionary, _about: About) -> void:
	player.cure(_ailment(step.ailment))


func _do_push(step: Dictionary, _about: About) -> void:
	player.push(player.forward() * step.ahead + Vector3.UP * step.up)


func _do_if(step: Dictionary, _about: About) -> Array:
	return step.then if _all_hold(step["if"]) else step["else"]


func _do_run(step: Dictionary, _about: About) -> Array:
	return _file.lists.get(step.steps, [])


func _do_film(step: Dictionary, _about: About) -> void:
	game.film(_place(step.position), _place(step.looks_at), maxf(step.seconds, 0.0))


func _do_film_end(_step: Dictionary, _about: About) -> void:
	game.end_film()


func _do_picture(step: Dictionary, _about: About) -> void:
	if step.file == "":
		_hide_picture.call(step.name)
	else:
		_show_picture.call(step.name, step.file, Vector2(step.across, step.down), step.height)


func _do_hud(step: Dictionary, _about: About) -> void:
	game.show_hud(step.shown)


func _do_the_end(step: Dictionary, _about: About) -> void:
	if step.ending:
		game.play_ending()
	else:
		game.return_to_title()


# ---- Sounds and music: save.story.music is what "play_music" asked for ----

func _do_play(step: Dictionary, _about: About) -> void:
	var file := "%s/%s" % [mod_id, step.file]
	if step.position.is_empty():
		game.play_file(file, step.loudness / 100.0)
	elif step.reach > 0.0:
		game.play_file_at(_place(step.position), file, _metres(step.reach), step.loudness / 100.0)
	else:
		game.play_file_at(_place(step.position), file, HEARD_WITHIN_M, step.loudness / 100.0)


func _do_play_music(step: Dictionary, _about: About) -> void:
	if step.file == "":
		_story().erase("music")
	else:
		_story().music = {"file": step.file, "loudness": step.loudness, "fade": step.fade}


func _look_at_music() -> void:
	var wanted: Dictionary = _story().get("music", {})
	if wanted.is_empty():
		for one: Dictionary in _file.music:
			if _is_here(one) and _all_hold(one["if"]):
				wanted = one
				break
	var file: String = wanted.get("file", "")
	if file == _music:
		return
	_music = file
	if file == "":
		game.stop_music(wanted.get("fade", _music_fade))
	else:
		_music_fade = wanted.fade
		game.play_music("%s/%s" % [mod_id, file], wanted.loudness / 100.0, wanted.fade)


# ---- Quests: save.story.quests has the stages each has come to, the last last ----

func _do_quest(step: Dictionary, _about: About) -> void:
	var stage: Dictionary = _file.stage_of(step.quest, step.stage)
	var stages: Array = _story().quests.get_or_add(step.quest, [])
	if stage.is_empty() or step.stage in stages:
		return
	stages.append(step.stage)
	game.notice("%s: %s" % ["Done" if stage.ends else "Journal", _filled(_file.quests[step.quest].title)])


# The quests as pages: those under way, then those done, and each what it has come to
func _do_journal(_step: Dictionary, _about: About) -> void:
	while true:
		var begun: Array = _story().quests.keys().filter(func(name: String) -> bool: return _file.quests.has(name))
		var under_way := begun.filter(func(name: String) -> bool: return not _is_over(name))
		var listed := under_way + begun.filter(_is_over)
		var lines := PackedStringArray()
		for name: String in listed:
			lines.append(_filled(_file.quests[name].title) + (" (done)" if _is_over(name) else ""))
		if lines.is_empty():
			await _talk("Journal", "Nothing is written here yet.")
			return
		lines.append("Close")
		var taken: int = await _talk("Journal", "%d to do." % under_way.size() if not under_way.is_empty() else "All of it is done.", lines)
		if taken < 0 or taken >= listed.size():
			return
		var said := PackedStringArray()
		for stage: String in _story().quests[listed[taken]]:
			said.append(_filled(_file.stage_of(listed[taken], stage).get("text", "")))
		await _talk(_filled(_file.quests[listed[taken]].title), _paragraph().join(said))


func _is_over(quest: String) -> bool:
	return _story().quests.get(quest, []).any(func(stage: String) -> bool: return _file.stage_of(quest, stage).get("ends", false))


# "stage" left out: it is begun and not over
func _is_quest(one: Dictionary) -> bool:
	var stages: Array = _story().quests.get(one.quest, [])
	return one.stage in stages if one.stage != "" else not stages.is_empty() and not _is_over(one.quest)


# ---- Shops ----

func _do_shop(step: Dictionary, about: About) -> void:
	var shop: Dictionary = _file.shops.get(step.shop, {})
	if shop.is_empty() or not _has_purse(shop):
		return
	var title := _title(shop, about)
	while true:
		var lines := PackedStringArray()
		var deals: Array[Callable] = []
		for goods: Dictionary in shop.sells:
			if _knows_item(goods.item) and _all_hold(goods["if"]) and _left_of(step.shop, goods) != 0:
				lines.append("%s   %d" % [_item_title(goods.item), goods.price])
				deals.append(_sell_to_player.bind(step.shop, shop, goods, title))
		for goods: Dictionary in shop.buys:
			if _knows_item(goods.item) and _all_hold(goods["if"]) and game.count_of(_thing(goods.item)) > 0:
				lines.append("Sell %s   %d" % [_item_title(goods.item), goods.price])
				deals.append(_buy_from_player.bind(shop, goods, title))
		lines.append("Leave")
		var words := _filled(shop.text) + _paragraph() + _money(shop)
		var taken: int = await _talk(title, words.strip_edges(), lines)
		if taken < 0 or taken >= deals.size():
			return
		await deals[taken].call()


func _sell_to_player(called: String, shop: Dictionary, goods: Dictionary, title: String) -> void:
	if game.count_of(_thing(goods.item)) >= _most_of(goods.item):
		await _talk(title, "You cannot carry more of these.")
		return
	if _purse(shop) < goods.price:
		await _talk(title, "That costs %d. %s" % [goods.price, _money(shop)])
		return
	if await _talk(title, "%s for %d? %s" % [_item_title(goods.item), goods.price, _money(shop)], ["Buy", "Do Not Buy"]) != 0:
		return
	_add_to_purse(shop, -goods.price)
	game.give(_thing(goods.item))
	var sold: Dictionary = _story().sold
	sold[_goods_key(called, goods)] = sold.get(_goods_key(called, goods), 0) + 1


func _buy_from_player(shop: Dictionary, goods: Dictionary, title: String) -> void:
	if _purse_room(shop) < goods.price:
		await _talk(title, "You cannot carry more %s." % _purse_title(shop))
		return
	if await _talk(title, "Sell %s for %d? %s" % [_item_title(goods.item), goods.price, _money(shop)], ["Sell", "Keep"]) == 0 \
			and game.take(_thing(goods.item)):
		_add_to_purse(shop, goods.price)


func _money(shop: Dictionary) -> String:
	return "You have %d %s." % [_purse(shop), _purse_title(shop)]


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
	return Array(player.worn()).any(func(item: Variant) -> bool: return _is_item(item, one.item))


func _is_ailment(one: Dictionary) -> bool:
	return player.ailment(_ailment(one.ailment)) >= maxi(one.get("at_least", 1), 1)


func _is_alive(one: Dictionary) -> bool:
	var creature := _creature(one.creature, About.new())
	return creature != null and creature.alive


func _is_setting(one: Dictionary) -> bool:
	return _setting.call(one.setting) == one.value


func _is_hp_below(one: Dictionary) -> bool:
	return player.hp * 100 < player.max_hp * one.percent


func _is_has_mp(one: Dictionary) -> bool:
	return player.mp >= one.at_least


func _is_on_ground(_one: Dictionary) -> bool:
	return player.on_ground


func _is_chance(one: Dictionary) -> bool:
	return randi_range(1, 100) <= one.percent


# ---- The things a story names ----

func _story() -> Dictionary:
	var story: Dictionary = save.get_or_add("story", {})
	for part: String in ["marks", "once", "sold", "quests"]:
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


# The one named, in play; "": the one it is about. Null when there is none
func _creature(given: Variant, about: About) -> Object:
	if given is String and given == "":
		return about.creature
	for creature: Object in _creatures():
		if _is_creature(creature, given):
			return creature
	return null


# A step's or a shop's title, or who speaks
func _title(of: Dictionary, about: About) -> String:
	return _filled(of.title) if of.get("title", "") != "" else about.speaker


# "{rats} rats" with the mark's number
func _filled(text: String) -> String:
	if not "{" in text:
		return text
	var out := text
	for name: String in _story().marks:
		out = out.replace("{%s}" % name, str(_mark(name)))
	return out
