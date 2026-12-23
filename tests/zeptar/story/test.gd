## Tests a mod's story without the game (tools/zeptar_story_test.py runs it): the reader of story.json, and each step and
## condition against a stand-in for the game that notes what it is asked.
extends SceneTree

const Story := preload("res://addons/verdot/zeptar/api/story.gd")
const StoryFile := preload("res://addons/verdot/story/story_file.gd")
const StoryTeller := preload("res://addons/verdot/zeptar/api/story_teller.gd")
const Words := preload("res://addons/verdot/zeptar/api/story_words.gd")

var host: Callable = _asked # (what game_link.gd looks for)
var _did := PackedStringArray()   # what the game was asked to do
var _bag := {}                    # item -> how many
var _flags := {}
var _answers: Array = []          # those the next pages get
var _pages: Array = []            # [title, words, choices] of those shown
var _far := 9000                  # millimetres to the player
var _noticed := false
var _at := Vector3.ZERO           # where the creature is
var _checked := 0
var _failed := 0
var _on_ground := [true] # what the player is, asked again and again; the last stays


signal _answered(choice: int)
signal _waited


func _initialize() -> void:
	_reader()
	await _steps()
	await _events()
	await _shops()
	await _quests()
	await _films()
	await _music()
	_people()
	print("%d checks, %d failed" % [_checked, _failed])
	quit(1 if _failed > 0 else 0)


# ---- The stand-in ----

func answer_of(_page: int) -> Signal:
	_answered.emit.call_deferred(_answers.pop_front() if not _answers.is_empty() else -1)
	return _answered


func wait(seconds: float) -> Signal:
	_did.append("wait %.1f" % seconds)
	_waited.emit.call_deferred()
	return _waited


func glide(object: ZeptarObject, to: Vector3, turned: Variant, seconds: float) -> Signal:
	_did.append("glide %d %s %s %s" % [object.number, to, turned, seconds])
	_waited.emit.call_deferred()
	return _waited


func follow(sound: ZeptarSound) -> void:
	_did.append("from %s %s %s" % [sound.place, sound.reach, sound.loudness])


func _asked(name: String, a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, e: Variant = null, f: Variant = null, _g: Variant = null) -> Variant:
	match name:
		"ask_page":
			_pages.append([a, b, c.split("\n", false)])
			return _pages.size()
		"count_of": return _bag.get(a, 0)
		"give": _bag[a] = _bag.get(a, 0) + b
		"take":
			if _bag.get(a, 0) < b:
				return false
			_bag[a] -= b
			return true
		"item_name": return "<%s>" % a
		"item_number": return 400 if a == "tale/blade" else -1
		"item_key": return "tale/blade" if a == 400 else ""
		"area": return 17
		"area_name": return "HALL"
		"area_number": return 17 if a == "tale/hall" else 101 if a == "tale/yard" else -1
		"flag": return _flags.get(a, false)
		"set_flag": _flags[a] = b
		"creatures": return "7,"
		"creature_alive": return true
		"creature_get": return {"place": 48, "action": -1, "player_distance": _far, "noticed": int(_noticed)}.get(b, 0)
		"creature_id": return "tale/smith"
		"creature_type_key": return "tale/man"
		"creature_name": return "SMITH"
		"creature_find_action": return {"stand": 0, "walk": 3, "run": 4}[b]
		"creature_position": return _at
		"player_position": return Vector3.ZERO
		"object_here": return true
		"object_id": return "tale/gate"
		"object_named": return 17 * 4096 + 9 if b == "tale/gate" else -1
		"player_get": return {"hp": 30, "max_hp": 100, "mp": 5, "max_mp": 50}.get(a, 0)
		"player_equipment": return 400 if a == ZeptarPlayer.Slot.RIGHT_HAND else -1
		"player_attribute": return 12
		"player_ailment": return 2 if a == ZeptarPlayer.Ailment.CURSE else 0
		"player_heading": return 1024
		"player_on_ground": return _on_ground.pop_front() if _on_ground.size() > 1 else _on_ground[0]
		"setting": return 2
		_: _did.append(" ".join([name, a, b, c, d, e, f].filter(func(one: Variant) -> bool: return one != null).map(func(one: Variant) -> String: return str(one))))
	return null


func _teller(story: Dictionary, save := {}) -> StoryTeller:
	var teller := StoryTeller.new()
	teller.game = ZeptarGame.new()
	teller.player = ZeptarPlayer.new()
	teller.save = save
	teller.mod_id = "tale"
	var file := StoryFile.of(JSON.stringify(story.merged({"format": 1})), Words)
	_check("no problems%s" % ["" if file.problems.is_empty() else ": " + "; ".join(file.problems)], file.problems.is_empty())
	teller.set_file(file)
	_did.clear()
	_pages.clear()
	return teller


func _frames() -> void:
	for i in 30:
		await process_frame


func _check(what: String, ok: bool) -> void:
	_checked += 1
	_failed += int(not ok)
	if not ok:
		print("FAIL %s" % what)


# (a script says only what it defines itself)
static func _has(script: Script, method: String) -> bool:
	return script != null and (script.get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == method)
			or _has(script.get_base_script(), method))


# ---- The reader ----

func _reader() -> void:
	var said := func(text: String) -> String: return "; ".join(StoryFile.of(text, Words).problems)
	_check("not JSON", "line 2" in said.call("{\n,}"))
	_check("no format", "format" in said.call("{}"))
	_check("a list", "format" in said.call("[]"))
	var bad := {"format": 1, "colour": 2, "events": [
			{"when": "dawn"},
			{"when": "area_entered", "do": [{"do": "dance"}, {"do": "give"}, {"do": "give", "item": -3}, {"do": "say", "text": 5},
				{"do": "notice", "text": "good", "loud": true}, 7, {"do": "run", "steps": "none"}, {"do": "shop", "shop": "none"}]},
			{"when": "came_near", "position": [1, 2]},
			{"when": "area_entered", "do": 3, "if": [{"is": "happy"}]}],
			"steps": [], "shops": {"a": {"sells": [{"item": 3}]}, "b": 4}}
	var file := StoryFile.of(JSON.stringify(bad), Words)
	_check("what is wrong is said: %s" % "\n".join(file.problems), file.problems.size() == 16)
	_check("events keep their places", file.events.size() == 4 and file.events[0].is_empty() and file.events[2].is_empty())
	_check("the good steps are left", file.events[1].do.map(func(step: Dictionary) -> String: return step.do) == ["notice", "run", "shop"])
	_check("a shop with bad goods is there without them", file.shops.keys() == ["a"] and file.shops.a.sells.is_empty() and file.shops.a.pays_with == 266)
	var deep: Array = []
	for i in 100:
		deep = [{"do": "if", "if": [], "then": deep}]
	_check("too deep", "within" in said.call(JSON.stringify({"format": 1, "steps": {"a": deep}})))
	for table: Dictionary in [Words.steps_of(Words), Words.CONDITIONS]:
		var prefix := "_do_" if table.has("say") else "_is_"
		for word: String in table:
			_check("%s%s is there" % [prefix, word], word == "stop" or _has(Story, prefix + word))
			for field: String in table[word]:
				_check("%s.%s has a kind and a default" % [word, field], table[word][field].size() == 2)


# ---- The steps ----

func _steps() -> void:
	var here := {"position": [1000, -2000, 3000]}
	var steps := [
		{"do": "say", "text": "Hello, {n} rats"}, {"do": "say", "title": "Me", "text": "x"}, {"do": "notice", "text": "{n}!"},
		{"do": "show_text", "name": "count", "text": "{n}"}, {"do": "give", "item": "blade", "count": 2}, {"do": "take", "item": "blade"},
		{"do": "give", "item": "not_there"}, {"do": "flag", "flag": 3}, {"do": "warp", "area": "yard"}, {"do": "warp", "area": 5, "heading": 1024}.merged(here),
		{"do": "sound", "sound": 9}, {"do": "wait", "seconds": 2}, {"do": "open"}, {"do": "open", "object": "gate"}, {"do": "remove", "object": 4}, {"do": "move", "object": 4, "seconds": 0.1}.merged(here), {"do": "show", "object": 4, "shown": false}, {"do": "show", "object": 4}, {"do": "spawn", "creature": "smith"}, {"do": "spawn", "creature": "smith", "position": [1000, -2000, 3000]},
		{"do": "face_player"}, {"do": "walk", "seconds": 0.2}.merged(here), {"do": "hurt", "by": 5}, {"do": "kill", "creature": "man"},
		{"do": "kill", "creature": "nobody"}, {"do": "spend_mp", "by": 3}, {"do": "pace", "percent": 150}, {"do": "push", "ahead": 6, "up": 4.5}, {"do": "hurt_player", "by": 4}, {"do": "heal", "hp": 10, "mp": 500}, {"do": "raise", "attribute": "speed", "by": 2},
		{"do": "equip", "item": "blade"}, {"do": "equip", "item": "not_there"}, {"do": "take_off", "item": "blade"}, {"do": "afflict", "ailment": "poison", "seconds": 1.5, "strength": 2}, {"do": "cure", "ailment": "acid_ward"},
		{"do": "raise", "attribute": "beauty"}, {"do": "mark", "name": "end"}]
	var teller := _teller({"events": [{"when": "creature_used", "creature": "smith", "do": [{"do": "add", "name": "n", "by": 4}] + steps}]})
	var talk := ZeptarTalk.new()
	talk.creature = ZeptarCreature.new(7)
	teller.on_creature_used(talk)
	await _frames()
	_check("the story talks, not the game", not talk.game_talks)
	_check("pages: %s" % [_pages], _pages == [["SMITH", "Hello, 4 rats", PackedStringArray()], ["Me", "x", PackedStringArray()]])
	_check("gave 2, took 1, nothing that is not there: %s" % _bag, _bag == {"tale/blade": 1})
	_check("the flag", _flags == {3: true})
	_check("marks", teller.save.story.marks == {"n": 4, "end": 1})
	var wanted := ["notice 4!", "show_text tale count 4 500 150", "warp tale/yard", "wait 0.5", "warp 5 (1.0, 2.0, -3.0) 1024", "wait 0.5", "play_sound 9 128", "wait 2.0",
			"object_open 69641", "object_remove 69636", "glide 69636 (1.0, 2.0, -3.0) <null> 0.1", "object_show 69636 false", "object_show 69636 true", "spawn tale/smith", "spawn tale/smith (1.0, 2.0, -3.0)", "creature_turn 7 0 true", "creature_turn 7 1838 false", "creature_roam 7",
			"creature_act 7 3", "wait 0.1", "creature_turn 7 1838 false", "creature_roam 7", "creature_act 7 3", "wait 0.1", "creature_hurt 7 5", "creature_hurt 7 32767",
			"player_set mp 2", "player_set_pace 150", "player_push (-6.0, 4.5, 0.0)", "player_hurt 4", "player_set hp 40", "player_set mp 50", "player_raise 1 2",
			"player_equip tale/blade -1", "player_take_off 3", "player_afflict 0 1500 2", "player_cure 11"]
	for i in maxi(wanted.size(), _did.size()):
		_check("step %d: %s, not %s" % [i, wanted.get(i) if i < wanted.size() else "", _did[i] if i < _did.size() else ""],
				i < wanted.size() and i < _did.size() and wanted[i] == _did[i])

	var held := ["marked", "has", "wears", "flag", "in_area", "alive", "quest", "setting", "attribute", "ailment", "hp_below", "has_mp", "on_ground", "chance"]
	var yes := [{"name": "m"}, {"item": "blade"}, {"item": 400}, {"flag": 3}, {"area": "hall"}, {"creature": 48}, {"quest": "q"}, {"setting": "s", "value": 2},
			{"attribute": "soul", "at_least": 12}, {"ailment": "curse", "at_least": 2}, {"percent": 31}, {"at_least": 5}, {}, {"percent": 100}]
	var no := [{"name": "m", "at_least": 2}, {"item": "blade", "count": 2}, {"item": 401}, {"flag": 4}, {"area": 18}, {"creature": 47}, {"quest": "p"}, {"setting": "s"},
			{"attribute": "soul", "at_least": 13}, {"ailment": "poison"}, {"percent": 30}, {"at_least": 6}, {}, {"percent": 0}]
	_check("every condition is tried", held == Words.CONDITIONS.keys())
	var tests := [{"do": "mark", "name": "m"}, {"do": "quest", "quest": "q", "stage": "a"}]
	for i in held.size():
		for given: Array in [[yes, "yes"], [no, "no"]]:
			var one: Dictionary = {"is": held[i]}.merged(given[0][i])
			tests.append({"do": "if", "if": [one], "then": [{"do": "add", "name": given[1]}], "else": [{"do": "add", "name": "not_" + given[1]}]})
			tests.append({"do": "if", "if": [one.merged({"not": true})], "then": [{"do": "add", "name": "turned_" + given[1]}]})
	_on_ground = [true, true, false]
	teller = _teller({"events": [{"when": "game_begun", "do": tests}], "quests": {"q": {"title": "Q", "stages": [{"stage": "a", "text": "A"}]}}})
	teller.on_loaded()
	teller.on_frame(0.1)
	await _frames()
	_check("conditions: %s" % teller.save.story.marks, teller.save.story.marks == {"m": 1, "yes": 14, "not_no": 14, "turned_no": 14})

	teller = _teller({"events": [{"when": "game_begun", "do": [{"do": "run", "steps": "round"}, {"do": "mark", "name": "after"}]}],
			"steps": {"round": [{"do": "add", "name": "n"}, {"do": "run", "steps": "round"}]}})
	teller.on_loaded()
	teller.on_frame(0.1)
	await _frames()
	_check("a story that goes round for ever is stopped: %s" % _did, _did.size() == 1 and "round for ever" in _did[0] and not teller.save.story.marks.has("after"))
	teller = _teller({"events": [{"when": "game_begun", "do": [{"do": "run", "steps": "menu"}, {"do": "mark", "name": "after"}]}],
			"steps": {"menu": [{"do": "ask", "text": "Again?", "choices": [{"text": "Yes", "do": [{"do": "add", "name": "n"}, {"do": "run", "steps": "menu"}]},
				{"text": "No", "do": [{"do": "stop"}]}, {"text": "Hidden", "if": [{"is": "flag", "flag": 30}]}]}]}})
	_answers = []
	_answers.resize(300)
	_answers.fill(0)
	_answers.append(1)
	teller.on_loaded()
	teller.on_frame(0.1)
	for i in 700:
		await process_frame
	_check("a talk comes back to its question 300 times, then stops: %s" % teller.save.story.marks, teller.save.story.marks == {"n": 300})
	_check("only the choices whose conditions hold", _pages[0][2] == PackedStringArray(["Yes", "No"]))


# ---- The events ----

func _events() -> void:
	var mark := func(name: String) -> Dictionary: return {"do": [{"do": "add", "name": name}]}
	var unmarked := func(name: String) -> Dictionary: return {"if": [{"is": "marked", "name": name, "not": true}]}
	var teller := _teller({"events": [
		{"when": "game_begun"}.merged(mark.call("begun")),
		{"when": "area_entered", "once": true}.merged(mark.call("once")),
		{"when": "area_entered", "area": "hall"}.merged(mark.call("hall")),
		{"when": "area_entered", "area": 3}.merged(mark.call("wrong")),
		{"when": "came_near", "position": [0, 0, 500]}.merged(mark.call("near")),
		{"when": "came_near", "position": [0, 0, 5000]}.merged(mark.call("wrong")),
		{"when": "creature_used", "creature": 48}.merged(mark.call("first")).merged(unmarked.call("first")),
		{"when": "creature_used", "creature": 48}.merged(mark.call("then")),
		{"when": "creature_used", "creature": 48}.merged(mark.call("wrong")),
		{"when": "creature_killed", "creature": "man"}.merged(mark.call("killed")),
		{"when": "object_used", "object": "gate"}.merged(mark.call("used")),
		{"when": "item_used", "item": "blade"}.merged(mark.call("item")),
		{"when": "item_picked_up", "item": 400}.merged(mark.call("picked")),
		{"when": "put_on", "item": "blade"}.merged(mark.call("put_on")),
		{"when": "key_pressed", "key": "sing"}.merged(mark.call("key")),
		{"when": "key_pressed", "key": "dance"}.merged(mark.call("wrong"))]})
	teller.on_loaded()
	teller.on_equipped(ZeptarPlayer.Slot.RIGHT_HAND, 400, -1)
	for i in 3:
		teller.on_area_entered(17)
	for i in 40:
		teller.on_frame(0.05)
	var talk := ZeptarTalk.new()
	talk.creature = ZeptarCreature.new(7)
	for i in 3:
		teller.on_creature_used(talk)
	teller.on_creature_killed(talk.creature)
	teller.on_object_used(ZeptarObject.new(17 * 4096 + 9))
	var use := ZeptarUse.new()
	use.item = 400
	use.used_up = true
	teller.on_item_used(use)
	teller.on_item_picked_up(400)
	teller.on_equipped(ZeptarPlayer.Slot.RIGHT_RESERVE, 400, -1)
	teller.on_equipped(ZeptarPlayer.Slot.RIGHT_HAND, 400, 3)
	teller.on_equipped(ZeptarPlayer.Slot.RIGHT_HAND, -1, 400)
	teller.on_key_pressed("sing")
	await _frames()
	var marks := {"begun": 1, "once": 1, "hall": 3, "near": 1, "first": 1, "then": 2, "killed": 1, "used": 1, "item": 1, "picked": 1, "put_on": 1, "key": 1}
	_check("events: %s" % teller.save.story.marks, teller.save.story.marks == marks)
	_check("an item used in a story is kept", not use.used_up)
	teller.on_loaded()
	teller.on_frame(0.1)
	_check("a game loaded was begun already", teller.save.story.marks.begun == 1)


# ---- Shops ----

func _shops() -> void:
	_bag = {266: 50, "tale/blade": 1}
	var teller := _teller({"events": [{"when": "game_begun", "do": [{"do": "shop", "shop": "smithy"}, {"do": "mark", "name": "left"}]}],
			"shops": {"smithy": {"title": "Smith", "sells": [{"item": 284, "price": 20, "stock": 1}, {"item": 285, "price": 60}, {"item": "nothing", "price": 1},
				{"item": 286, "price": 1, "if": [{"is": "marked", "name": "friend"}]}], "buys": [{"item": "blade", "price": 30}]}}})
	# too dear; bought (the first goods); then 285 is first, Sell second
	_answers = [1, -1, 0, 0, 1, 0, 0, 0, 1]
	teller.on_loaded()
	teller.on_frame(0.1)
	await _frames()
	_check("goods: %s" % [_pages[0]], _pages[0] == ["Smith", "You have 50 <266>.", PackedStringArray(["<284>   20", "<285>   60", "Sell <tale/blade>   30", "Leave"])])
	_check("too dear: %s" % [_pages[1]], "That costs 60" in _pages[1][1])
	_check("then without what is sold out: %s" % [_pages[4]], _pages[4][2] == PackedStringArray(["<285>   60", "Sell <tale/blade>   30", "Leave"]))
	_check("bought, sold and paid: %s" % _bag, _bag == {266: 0, "tale/blade": 0, 284: 1, 285: 1})
	_check("the stock is kept: %s" % teller.save.story, teller.save.story.sold == {"smithy:284": 1, "smithy:285": 1} and teller.save.story.marks == {"left": 1})


# ---- Quests ----

func _quests() -> void:
	_check("a stage there is not", "stage" in StoryFile.of(JSON.stringify({"format": 1, "quests": {"a": {"title": "A"}},
			"steps": {"s": [{"do": "quest", "quest": "a", "stage": "x"}]}}), Words).problems[0])
	var teller := _teller({"events": [{"when": "key_pressed", "key": "journal", "do": [{"do": "journal"}]},
			{"when": "key_pressed", "key": "ask", "do": [{"do": "quest", "quest": "rats", "stage": "asked"}, {"do": "quest", "quest": "rats", "stage": "asked"}, {"do": "quest", "quest": "bell", "stage": "rung"}]},
			{"when": "key_pressed", "key": "end", "do": [{"do": "quest", "quest": "rats", "stage": "over"},
				{"do": "if", "if": [{"is": "quest", "quest": "rats"}], "then": [{"do": "mark", "name": "wrong"}]},
				{"do": "if", "if": [{"is": "quest", "quest": "rats", "stage": "over"}], "then": [{"do": "mark", "name": "right"}]}]}],
			"quests": {"rats": {"title": "Rats", "stages": [{"stage": "asked", "text": "Kill them."}, {"stage": "over", "text": "They are dead.", "ends": true}]},
				"bell": {"title": "The Bell", "stages": [{"stage": "rung", "text": "Who rang it?"}]}}})
	teller.on_key_pressed("journal")
	await _frames()
	_check("an empty journal", _pages == [["Journal", "Nothing is written here yet.", PackedStringArray()]])
	teller.on_key_pressed("ask")
	await _frames()
	_check("a quest is told once: %s" % _did, _did == PackedStringArray(["notice Journal: Rats", "notice Journal: The Bell"]))
	teller.on_key_pressed("end")
	_pages.clear()
	_answers = [1, 0, 2]
	teller.on_key_pressed("journal")
	await _frames()
	_check("the journal: %s" % [_pages], _pages[0] == ["Journal", "1 to do.", PackedStringArray(["The Bell", "Rats (done)", "Close"])]
			and _pages[1] == ["Rats", "Kill them.\n\nThey are dead.", PackedStringArray()] and _pages.size() == 3)
	_check("  what it has come to: %s" % teller.save.story, teller.save.story.marks == {"right": 1} and _did[2] == "notice Done: Rats")


# ---- A film ----

func _films() -> void:
	var teller := _teller({"events": [{"when": "key_pressed", "key": "see", "do": [
			{"do": "film", "position": [1000, -2000, 3000], "looks_at": [1000, -2000, 2000]},
			{"do": "film", "position": [1000, -2000, 3000], "looks_at": [2000, -1000, 3000], "seconds": 1.5}, {"do": "film_end"},
			{"do": "picture", "name": "map", "file": "ui/map.png", "down": 1, "height": 0.5}, {"do": "picture", "name": "map"}, {"do": "hud", "shown": false}, {"do": "the_end"}, {"do": "the_end", "ending": false}]}]})
	teller.on_key_pressed("see")
	_check("a film: %s" % _did, _did == PackedStringArray(["film (1.0, 2.0, -3.0) -180.0 0.0 0.0", "film (1.0, 2.0, -3.0) -90.0 45.0 1.5", "end_film", "show_picture tale map ui/map.png 500 1000 500", "hide_picture tale map", "show_hud false",
			"leave_game ending", "leave_game title"]))


# ---- Sounds and music ----

func _music() -> void:
	_check("a file that is no picture", "file" in StoryFile.of(JSON.stringify({"format": 1, "steps": {"a": [{"do": "picture", "name": "a", "file": "a.jpg"}]}}), Words).problems[0])
	_check("a file that is no sound", "file" in StoryFile.of(JSON.stringify({"format": 1, "music": [{"file": "a.mp3"}]}), Words).problems[0])
	var story := {"events": [
			{"when": "key_pressed", "key": "bell", "do": [{"do": "play", "file": "a.ogg", "loudness": 50}, {"do": "play", "file": "b.wav", "position": [1000, -2000, 3000]},
				{"do": "play", "file": "b.wav", "position": [1000, -2000, 3000], "reach": 5000}]},
			{"when": "key_pressed", "key": "fight", "do": [{"do": "play_music", "file": "fight.ogg", "fade": 0}, {"do": "mark", "name": "won"}]},
			{"when": "key_pressed", "key": "over", "do": [{"do": "play_music"}]}],
			"music": [{"area": 18, "file": "no.ogg"}, {"if": [{"is": "marked", "name": "won"}], "file": "calm.ogg", "loudness": 80}, {"area": "hall", "file": "hall.ogg"}]}
	var teller := _teller(story)
	teller.on_key_pressed("bell")
	await _frames()
	_check("sounds: %s" % _did, _did == PackedStringArray(["play_file tale/a.ogg 0.5", "play_file tale/b.wav 0.0", "from (1.0, 2.0, -3.0) 20.0 1.0",
			"play_file tale/b.wav 0.0", "from (1.0, 2.0, -3.0) 5.0 1.0"]))
	_did.clear()
	teller.on_loaded()
	for key: String in ["", "", "fight", "over"]:
		teller.on_key_pressed(key)
		teller.on_frame(0.2)
	_check("music: %s" % _did, _did == PackedStringArray(["play_music_file tale/hall.ogg 1.0 2.0", "play_music_file tale/fight.ogg 1.0 0.0", "play_music_file tale/calm.ogg 0.8 2.0"]))
	teller.on_key_pressed("fight")
	var again := _teller(story, teller.save)
	again.on_loaded()
	again.on_frame(0.2)
	_check("  goes on from a save: %s" % _did, _did == PackedStringArray(["play_music_file tale/fight.ogg 1.0 0.0"]))
	_did.clear()
	again = _teller({"music": [{"if": [{"is": "marked", "name": "won", "not": true}], "file": "hall.ogg", "fade": 0.5}]})
	again.on_frame(0.2)
	again.save.story.marks.won = 1
	again.on_frame(0.2)
	_check("  ends when nothing says there is any: %s" % _did, _did == PackedStringArray(["play_music_file tale/hall.ogg 1.0 0.5", "stop_music 0.5"]))


# ---- People ----

func _people() -> void:
	var creature := ZeptarCreature.new(7)
	var acts := func(person: Dictionary, more: Array = []) -> StoryTeller:
		var teller := _teller({"people": [{"creature": "smith"}.merged(person, true)] + more})
		teller.on_creature_choosing(creature)
		return teller
	var did := func() -> String: return "; ".join(Array(_did).filter(func(line: String) -> bool: return line.begins_with("creature_act")))
	acts.call({})
	_check("one stands: %s" % _did, _did == PackedStringArray(["creature_act 7 0"]))
	_far = 3000
	acts.call({})
	_check("  and looks at the player who is near", _did.size() == 2 and _did[0].begins_with("creature_turn 7"))
	var teller: StoryTeller = acts.call({"does": "walk", "path": [[1000, 0, 0], [0, 0, 5000]]})
	_check("one walks its path: %s" % _did, did.call() == "creature_act 7 3" and "creature_turn 7 1024 false" in _did)
	_at = Vector3(1, 0, 0)
	_did.clear()
	teller.on_creature_choosing(creature)
	_check("  to its next place: %s" % _did, did.call() == "creature_act 7 3" and not "creature_turn 7 1024 false" in _did)
	acts.call({"does": "walk"})
	_check("  or stands without one", did.call() == "creature_act 7 0")
	acts.call({"does": "follow"})
	_far = 9000
	_check("one that follows walks", did.call() == "creature_act 7 3")
	acts.call({"does": "follow"})
	_check("  runs when it is far behind", did.call() == "creature_act 7 4")
	_far = 1000
	acts.call({"does": "follow"})
	_check("  and stands beside the player", did.call() == "creature_act 7 0")
	teller = acts.call({"does": "wander", "reach": 3000})
	for i in 50:
		teller.on_creature_choosing(creature)
	_check("one wanders", "creature_act 7 3" in _did and "creature_act 7 0" in _did)

	var hit := ZeptarHit.new()
	hit.creature = creature
	hit.damage = 5
	teller = acts.call({"fights": "when_hurt"})
	teller.on_creature_hurt(hit)
	_did.clear()
	teller.on_creature_choosing(creature)
	_check("one that was hurt fights", _did.is_empty() and hit.damage == 5)
	_noticed = true
	acts.call({"fights": "when_near"})
	_check("one that sees the player fights", _did.is_empty())
	teller = acts.call({"safe": true})
	teller.on_creature_hurt(hit)
	_check("one is safe", hit.damage == 0)
	acts.call({"creature": "nobody"})
	_check("another is as the game has it", _did.is_empty())
	acts.call({"if": [{"is": "marked", "name": "x"}]}, [{"creature": "man", "does": "walk", "path": [[90000, 0, 0]]}])
	_check("the first whose conditions hold counts: %s" % _did, did.call() == "creature_act 7 3")
	_check("what one does is said wrong", "does" in StoryFile.of('{"format": 1, "people": [{"creature": 1, "does": "sing"}]}', Words).problems[0])
