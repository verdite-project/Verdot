## Tests a Holyland mod's story without the game (tools/story_test.py runs it): each step and condition of its own against a stand-in
## for the game that notes what it is asked. What all games' stories share, the reader too, is tested with Zeptar's.
extends SceneTree

const Glides := preload("res://addons/verdot/story/glides.gd")
const Story := preload("res://addons/verdot/holyland/api/story.gd")
const StoryFile := preload("res://addons/verdot/story/story_file.gd")
const StoryTeller := preload("res://addons/verdot/holyland/api/story_teller.gd")
const Words := preload("res://addons/verdot/holyland/api/story_words.gd")

var host: Callable = _asked # (what game_link.gd looks for)
var _did := PackedStringArray()
var _bag := {}
var _player := {"gold": 50, "level": 4, "base_strength": 12}
var _story_flags := {}
var _answers: Array = []
var _pages: Array = []
var _map := 0
var _far := 9.0
var _sees := false
var _at := Vector3.ZERO
var _checked := 0
var _failed := 0
var _on_ground := [true] # what the player is, asked again and again; the last stays


func _initialize() -> void:
	_tables()
	await _steps()
	_on_the_way()
	await _conditions()
	await _events()
	await _over_maps()
	await _shops()
	_people()
	print("%d checks, %d failed" % [_checked, _failed])
	quit(1 if _failed > 0 else 0)


# ---- The stand-in ----

func talk(words: String, choices: String) -> int:
	_pages.append([words, choices.split("\n", false)])
	await process_frame
	return _answers.pop_front() if not _answers.is_empty() else -1


func glide(object: HolylandObject, to: Vector3, turned: Variant, seconds: float) -> Signal:
	_did.append("glide %d %s %s %s" % [object.number, to, turned, seconds])
	return process_frame


func follow(sound: HolylandSound) -> void:
	_did.append("from %s %s %s" % [sound.place, sound.reach, sound.loudness])


func _asked(name: String, a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, _e: Variant = null, _f: Variant = null, _g: Variant = null) -> Variant:
	match name:
		"count_of": return _bag.get(a, 0)
		"give":
			_bag[a] = _bag.get(a, 0) + b
			return true
		"take":
			if _bag.get(a, 0) < b:
				return false
			_bag[a] -= b
			return true
		"item_title": return "<%s>" % a
		"item_most": return 0 if a == "tale/nothing" else 1 if a == "tale/blade" else 99
		"map": return _map
		"player_get": return _player.get(a, 0)
		"player_set": _player[a] = b
		"enemy_hp", "player_mp", "player_max_mp": return 0
		"player_hp": return 30
		"player_max_hp": return 100
		"player_worn": return "tale/ring,23"
		"ailment_left": return 1500 if a == HolylandPlayer.Ailment.CURSE else 0
		"player_position": return Vector3.ZERO
		"story": return _story_flags.get("%s %s %s" % [a, b, c], 0)
		"set_story": _story_flags["%s %s %s" % [a, b, c if a == "map" else null]] = d if a == "map" else c
		"enemies": return "7,8"
		"enemy_alive", "enemy_takes_orders": return a == 7
		"enemy_number": return 48 if a == 7 else 49
		"enemy_kind_name": return "tale/smith" if a == 7 else "107"
		"enemy_position": return _at
		"enemy_player_distance": return _far
		"enemy_sees_player": return _sees
		"object_here", "object_open": return a == 9
		"setting": return 2
		"warp", "enter":
			_did.append("%s %s %s" % [name, a, b])
			return true
		"player_heading": return 90000
		"player_on_ground": return _on_ground.pop_front() if _on_ground.size() > 1 else _on_ground[0]
		_: _did.append(" ".join([name, a, b, c].filter(func(one: Variant) -> bool: return one != null).map(func(one: Variant) -> String: return str(one))))
	return null


func _teller(story: Dictionary) -> StoryTeller:
	var teller := StoryTeller.new()
	teller.game = HolylandGame.new()
	teller.player = HolylandPlayer.new()
	teller.save = {}
	teller.mod_id = "tale"
	var file := StoryFile.of(JSON.stringify(story.merged({"format": 1})), Words)
	_check("no problems: %s" % "; ".join(file.problems), file.problems.is_empty())
	teller.set_file(file)
	_did.clear()
	_pages.clear()
	return teller


# Frames of the engine's, and of the game's when `teller` is given
func _frames(teller: StoryTeller = null, seconds := 0.0) -> void:
	for i in 20:
		if teller != null:
			teller.on_frame(seconds / 20.0)
		await process_frame


func _check(what: String, ok: bool) -> void:
	_checked += 1
	_failed += int(not ok)
	if not ok:
		print("FAIL %s" % what)


func _begun(story: Dictionary) -> StoryTeller:
	var teller := _teller(story)
	teller.on_loaded()
	await _frames(teller, 1.0)
	return teller


# ---- The tables ----

# (a script says only what it defines itself)
static func _has(script: Script, method: String) -> bool:
	return script != null and (script.get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == method)
			or _has(script.get_base_script(), method))


func _tables() -> void:
	for table: Dictionary in [Words.steps_of(Words), Words.CONDITIONS]:
		var prefix := "_do_" if table.has("say") else "_is_"
		for word: String in table:
			_check("%s%s is there" % [prefix, word], word == "stop" or _has(Story, prefix + word))
	var said: Callable = func(step: Dictionary) -> String:
		return "; ".join(StoryFile.of(JSON.stringify({"format": 1, "steps": {"a": [step]}}), Words).problems)
	_check("a screen there is not", "screen" in said.call({"do": "screen", "screen": "map"}))
	_check("a map by name", "map" in said.call({"do": "warp", "map": "village"}))
	_check("an attribute there is not", "attribute" in said.call({"do": "raise", "attribute": "beauty"}))


# ---- The steps ----

func _steps() -> void:
	var here := {"position": [100, -200, 300]}
	var teller := _teller({"events": [{"when": "creature_used", "creature": "smith", "do": [
		{"do": "add", "name": "n", "by": 4}, {"do": "say", "text": "Hello, {n} rats"}, {"do": "notice", "text": "{n}!"},
		{"do": "give", "item": "herb", "count": 2}, {"do": "take", "item": "herb"}, {"do": "give", "item": "nothing"},
		{"do": "gold", "by": -20}, {"do": "gold", "by": -200}, {"do": "gold", "by": 70}, {"do": "experience", "by": 5}, {"do": "teach", "magic": 12},
		{"do": "cast", "magic": "frost"}, {"do": "raise", "attribute": "strength", "by": 2}, {"do": "flag", "flag": 3}, {"do": "value", "value": 9, "to": 200},
		{"do": "map_flag", "flag": 5, "map": 2}, {"do": "map_flag", "flag": 6}, {"do": "sound", "sound": 9}, {"do": "sound", "sound": 9, "bank": "menu"},
		{"do": "play", "file": "a.ogg"}, {"do": "music", "music": 4}, {"do": "signal", "object": 9}, {"do": "signal", "object": 9, "on": false}, {"do": "signal", "object": 10},
		{"do": "move", "object": 9, "seconds": 0.1}.merged(here), {"do": "show", "object": 9, "shown": false}, {"do": "show", "object": 10}, {"do": "shatter", "object": 9},
		{"do": "run_script", "script": 31}, {"do": "spawn", "enemy": 12}, {"do": "spawn", "enemy": 13}.merged(here), {"do": "face_player"}, {"do": "face_player", "creature": "kind 107"}, {"do": "walk", "seconds": 0.05}.merged(here), {"do": "hurt", "by": 5},
		{"do": "kill"}, {"do": "spend_mp", "by": 3}, {"do": "equip", "item": "herb"}, {"do": "equip", "item": "nothing"}, {"do": "take_off", "item": 23}, {"do": "afflict", "ailment": "curse", "seconds": 1.5}, {"do": "cure", "ailment": "magic_seal"}, {"do": "pace", "percent": 150}, {"do": "push", "ahead": 6, "up": 4.5}, {"do": "hurt_player", "by": 4}, {"do": "heal", "hp": 10}, {"do": "picture", "name": "map", "file": "ui/map.png"}, {"do": "picture", "name": "map"}, {"do": "hud"}, {"do": "screen", "screen": "trade", "trader": 2}, {"do": "screen", "screen": "save"},
		{"do": "warp", "map": 0, "heading": 90}.merged(here), {"do": "mark", "name": "end"}]}]})
	var used := HolylandTalk.new()
	used.enemy = HolylandEnemy.new(7)
	used.game_talks = true
	teller.on_enemy_used(used)
	await _frames(teller, 1.0)
	_check("the story talks, not the game", not used.game_talks)
	_check("pages: %s" % [_pages], _pages == [["Hello, 4 rats", PackedStringArray()]])
	_check("gave 2, took 1, nothing that is not there: %s" % _bag, _bag == {"tale/herb": 1})
	_check("the player: %s" % _player, _player.gold == 70 and _player.base_strength == 14)
	_check("flags: %s" % _story_flags, _story_flags == {"flag 3 <null>": 1, "value 9 <null>": 200, "map 2 5": 1, "map 0 6": 1})
	_check("marks", teller.save.story.marks == {"n": 4, "end": 1})
	var wanted := ["notice 4! 4.0", "player_gain_experience 5", "teach_magic 12", "launch_magic tale/frost", "play_sound common 9 100", "play_sound menu 9 100",
			"play_file tale/a.ogg 1.0", "stop_music 2.0", "play_music 4", "object_signal 9 1", "object_signal 9 0", "glide 9 (1.0, 2.0, -3.0) <null> 0.1", "object_show 9 false", "object_break 9", "run_script 31", "spawn 12", "spawn 13 (1.0, 2.0, -3.0)", "enemy_order 7 turn player", "enemy_order 7 walk (1.0, 2.0, -3.0)",
			"enemy_set_hp 7 0", "enemy_set_hp 7 0", "player_set_mp 0", "equip tale/herb", "take_off 23", "afflict 3 1500", "cure 5", "player_set_pace 150", "player_push (-6.0, 4.5, 0.0)", "player_hurt 4", "player_set_hp 40", "player_set_mp 0", "show_picture tale map ui/map.png", "hide_picture tale map", "show_hud true", "open_screen trade 2", "open_screen save 0", "warp 0 (1.0, 2.0, -3.0)"]
	for i in maxi(wanted.size(), _did.size()):
		_check("step %d: %s, not %s" % [i, wanted[i] if i < wanted.size() else "", _did[i] if i < _did.size() else ""],
				i < wanted.size() and i < _did.size() and wanted[i] == _did[i])


# ---- Objects on their way ----

class Thing:
	var number := 1
	var here := true
	var position := Vector3()
	var rotation_degrees := Vector3(0, 170, 0)


func _on_the_way() -> void:
	var glides := Glides.new()
	var thing := Thing.new()
	var ends: Array[String] = []
	glides.begin(thing, Vector3(4, 0, 0), Vector3(0, -170, 0), 2.0).connect(ends.append.bind("turned"))
	glides.frame(0.5)
	_check("a quarter of the way: %s" % thing.position, thing.position.is_equal_approx(Vector3(1, 0, 0)))
	_check("  turned the short way: %s" % thing.rotation_degrees, is_equal_approx(thing.rotation_degrees.y, 175.0))
	glides.begin(thing, Vector3(1, 3, 0), null, 1.0).connect(ends.append.bind("up"))
	_check("another ends the first", ends == ["turned"])
	glides.frame(0.4)
	glides.frame(5.0)
	glides.frame(5.0)
	_check("there, once: %s %s" % [thing.position, ends], thing.position == Vector3(1, 3, 0) and ends == ["turned", "up"])
	glides.begin(thing, Vector3(), null, 0.0)
	glides.frame(0.01)
	_check("at once", thing.position == Vector3())
	glides.begin(thing, Vector3(9, 9, 9), null, 1.0).connect(ends.append.bind("gone"))
	thing.here = false
	glides.frame(1.0)
	thing.here = true
	glides.frame(1.0)
	_check("its map was left", thing.position == Vector3() and ends.size() == 2)


# ---- The conditions ----

func _conditions() -> void:
	var tried := {
		"has_gold": [{"at_least": 70}, {"at_least": 71}], "wears": [{"item": "ring"}, {"item": 24}], "flag": [{"flag": 3}, {"flag": 4}],
		"value": [{"value": 9, "at_least": 200}, {"value": 9, "at_least": 201}], "map_flag": [{"flag": 5, "map": 2}, {"flag": 5}],
		"in_map": [{"map": 0}, {"map": 1}], "open": [{"object": 9}, {"object": 10}], "alive": [{"creature": 48}, {"creature": "kind 107"}],
		"level": [{"at_least": 4}, {"at_least": 5}], "attribute": [{"attribute": "strength", "at_least": 14}, {"attribute": "strength", "at_least": 15}],
		"has": [{"item": "herb"}, {"item": "herb", "count": 2}], "setting": [{"setting": "s", "value": 2}, {"setting": "s"}],
		"hp_below": [{"percent": 31}, {"percent": 30}], "ailment": [{"ailment": "curse"}, {"ailment": "poison"}], "on_ground": [{}, {}], "has_mp": [{"at_least": 0}, {"at_least": 1}], "chance": [{"percent": 100}, {"percent": 0}],
		"marked": [{"name": "tried"}, {"name": "tried", "at_least": 2}], "quest": [{"quest": "q", "stage": "a"}, {"quest": "q", "stage": "b"}]}
	_check("every condition is tried", tried.has_all(Words.CONDITIONS.keys()))
	var steps := [{"do": "mark", "name": "tried"}, {"do": "quest", "quest": "q", "stage": "a"}]
	for word: String in tried:
		for i in 2:
			steps.append({"do": "if", "if": [{"is": word}.merged(tried[word][i])], "then": [{"do": "mark", "name": "%s %d" % [word, i]}]})
	_on_ground = [true, false]
	var teller: StoryTeller = await _begun({"events": [{"when": "game_begun", "do": steps}],
			"quests": {"q": {"title": "Q", "stages": [{"stage": "a", "text": "A"}, {"stage": "b", "text": "B"}]}}})
	var marks: Dictionary = teller.save.story.marks
	for word: String in tried:
		_check("\"%s\" holds, and does not: %s" % [word, tried[word]], marks.has(word + " 0") and not marks.has(word + " 1"))


# ---- The events ----

func _events() -> void:
	var mark := func(name: String) -> Dictionary: return {"do": [{"do": "add", "name": name}]}
	var teller := _teller({"events": [
		{"when": "map_entered", "map": 0}.merged(mark.call("map")), {"when": "map_entered", "map": 3}.merged(mark.call("wrong")),
		{"when": "came_near", "position": [0, 0, 150]}.merged(mark.call("near")), {"when": "came_near", "position": [0, 0, 250]}.merged(mark.call("wrong")),
		{"when": "creature_killed", "creature": "kind 107"}.merged(mark.call("killed")), {"when": "creature_killed", "creature": 48}.merged(mark.call("wrong")),
		{"when": "object_used", "object": 9, "stays_shut": true}.merged(mark.call("shut")), {"when": "object_used", "object": 10}.merged(mark.call("used")),
		{"when": "item_used", "item": "herb", "used_up": true}.merged(mark.call("item")), {"when": "item_picked_up", "item": 23}.merged(mark.call("picked")),
		{"when": "magic_cast", "magic": "frost"}.merged(mark.call("magic")), {"when": "put_on", "item": "ring"}.merged(mark.call("put_on")), {"when": "key_pressed", "key": "sing"}.merged(mark.call("key"))]})
	teller.on_loaded()
	teller.on_equipped(HolylandPlayer.Slot.RING, "tale/ring", "")
	teller.on_map_entered(0)
	await _frames(teller, 1.0)
	teller.on_equipped(HolylandPlayer.Slot.RING, "tale/ring", "23")
	teller.on_equipped(HolylandPlayer.Slot.RING, "", "tale/ring")
	teller.on_enemy_killed(HolylandEnemy.new(8))
	for row: int in [9, 10]:
		var use := HolylandObjectUse.new()
		use.object = HolylandObject.new(row)
		teller.on_object_used(use)
		_check("object %d" % row, use.game_uses == (row == 10))
	var item := HolylandUse.new()
	item.item = "tale/herb"
	teller.on_item_using(item)
	_check("an item of the story is used up when it says so", item.used_up and not item.refused)
	teller.on_item_picked_up("23")
	teller.on_magic_cast("tale/frost")
	teller.on_key_pressed("sing")
	await _frames()
	_check("events: %s" % teller.save.story.marks,
			teller.save.story.marks == {"map": 1, "near": 1, "killed": 1, "shut": 1, "used": 1, "item": 1, "picked": 1, "magic": 1, "put_on": 1, "key": 1})


# Steps go on in the map a warp leads to, and a wait over one; not over a load
func _over_maps() -> void:
	var story := {"events": [{"when": "key_pressed", "key": "go", "do": [{"do": "warp", "map": 3}, {"do": "mark", "name": "there"}, {"do": "wait", "seconds": 2},
			{"do": "mark", "name": "later"}]}]}
	var teller := _teller(story)
	teller.on_loaded()
	teller.on_key_pressed("go")
	await _frames(teller, 1.0)
	_check("nothing more before the player is there: %s" % teller.save.story.marks, teller.save.story.marks.is_empty())
	_map = 3
	teller.on_map_entered(3)
	await _frames(teller, 1.5)
	_check("then the next step", teller.save.story.marks == {"there": 1})
	teller.on_map_entered(4)
	await _frames(teller, 1.0)
	_check("a wait lasts into another map", teller.save.story.marks == {"there": 1, "later": 1})
	_map = 0
	teller.on_key_pressed("go")
	teller.save.clear()
	teller.on_loaded()
	teller.on_map_entered(0)
	await _frames(teller, 5.0)
	_check("steps from before a load are not gone on with: %s" % teller.save.story, teller.save.story.marks.is_empty())


# ---- Shops ----

func _shops() -> void:
	_bag = {"tale/herb": 1}
	_player.gold = 100
	_answers = [0, 0, 1, 0, 3] # the blade; then the herb sold; then leave
	var teller: StoryTeller = await _begun({"events": [{"when": "game_begun", "do": [{"do": "shop", "shop": "a"}, {"do": "mark", "name": "left"}]}], "shops": {"a": {
			"sells": [{"item": "blade", "price": 80}, {"item": "nothing", "price": 1}], "buys": [{"item": "herb", "price": 5}]}}})
	_check("goods: %s" % [_pages[0]], _pages[0] == ["You have 100 gold.", PackedStringArray(["<tale/blade>   80", "Sell <tale/herb>   5", "Leave"])])
	_check("bought and sold: %s %d" % [_bag, _player.gold], _bag == {"tale/herb": 0, "tale/blade": 1} and _player.gold == 25)
	_check("left", teller.save.story.marks == {"left": 1})
	_answers = [0, 0]
	teller = await _begun({"events": [{"when": "game_begun", "do": [{"do": "shop", "shop": "a"}]}], "shops": {"a": {"sells": [{"item": "blade", "price": 5}]}}})
	_check("one blade is all one can carry: %s" % [_pages[1]], "cannot carry" in _pages[1][0] and _player.gold == 25)
	_bag = {"tale/herb": 6}
	_answers = [0, 0, 1]
	await _begun({"events": [{"when": "game_begun", "do": [{"do": "shop", "shop": "a"}]}], "shops": {"a": {"pays_with": "herb", "sells": [{"item": 23, "price": 5}]}}})
	_check("paid with an item: %s" % _bag, _bag == {"tale/herb": 1, 23: 1} or _bag == {"tale/herb": 1, "23": 1})


# ---- People ----

func _people() -> void:
	var enemy := HolylandEnemy.new(7)
	var does := func(person: Dictionary) -> String:
		var teller := _teller({"people": [{"creature": "smith"}.merged(person)]})
		teller.on_enemy_thinking(enemy)
		return "; ".join(_did).replace("enemy_order 7 ", "")
	_check("one stands", does.call({}) == "stand")
	_check("one walks its path", does.call({"does": "walk", "path": [[500, 0, 0]]}) == "walk (5.0, 0.0, 0.0)")
	_check("one follows", does.call({"does": "follow"}) == "run player")
	_check("one of another map", does.call({"map": 4}) == "")
	_check("one that sees nobody does not fight", does.call({"fights": "when_near"}) == "stand")
	_sees = true
	_check("one that fights comes", does.call({"fights": "when_near"}) == "run player")
	_far = 1.0
	_check("  and strikes", does.call({"fights": "when_near"}) == "melee 0")
	_check("one that does not looks at the player", does.call({}) == "turn player")
	var teller := _teller({"people": [{"creature": 48, "fights": "when_hurt"}, {"creature": "kind 107", "safe": true}]})
	teller.on_enemy_thinking(enemy)
	var hit := HolylandHit.new()
	hit.target = enemy
	hit.damage = 5
	teller.on_enemy_hurting(hit)
	teller.on_enemy_thinking(enemy)
	_check("one that is hurt fights: %s" % _did, _did == PackedStringArray(["enemy_order 7 turn player", "enemy_order 7 melee 0"]) and hit.damage == 5)
	hit.target = HolylandEnemy.new(8)
	teller.on_enemy_hurting(hit)
	_check("one is safe", hit.damage == 0)
