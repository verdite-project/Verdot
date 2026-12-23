## The main loop of Zeptar's scripts (port/scripts/scripts.cpp runs Godot with it): it makes the mods' behaviours, tells
## them what happens in the game, keeps their waits and their `save`, and turns off one with too many errors.
## Not for mods: nothing here is called from their scripts but wait().
extends SceneTree

const ERRORS_OFF := 5
const SLOW_USEC := 2000 # a frame's scripts that take longer are said in the log
const NO_AREA := -1
const BUTTONS: Array[String] = ["up", "down", "left", "right", "accept", "back"] # (as the game numbers them)
const Glides := preload("../../story/glides.gd")
const StoryFile := preload("../../story/story_file.gd")
const StoryTeller := preload("story_teller.gd")

# (PortScriptsEvent's order, port/include/port/scripts.h)
enum { FRAME, LOADED, AREA_ENTERED, ITEM_USED, ITEM_PICKED_UP, PLAYER_HURT, CREATURE_HURT, CREATURE_KILLED,
	CREATURE_SPAWNED, CREATURE_GONE, CREATURE_CHOOSING, MAGIC_CAST, OBJECT_USED, KEY_PRESSED, PAGE_ANSWERED, CREATURE_USED, BUTTON_PRESSED, SHOT_FIRED, GEAR_CHANGED }

## The game's function for scripts (game_link.gd), set by the game before anything else
var host: Callable

var _game := ZeptarGame.new()
var _player := ZeptarPlayer.new()
var _mods := {} # mod id -> its script's path, "" none
var _given := {} # list -> {area -> {number -> [mod, script's path]}}: the records with a behaviour
var _keys := {} # number -> [mod, the key in its mod.json]
var _of_mod: Array[ZeptarModBehavior] = []
var _of_item := {} # item -> its behaviour
var _of_magic := {} # magic -> its behaviour
var _of_object := {} # object's number -> its behaviour
var _of_creature := {} # handle -> its behaviours, for each creature in play: the creature's own and its kind's
var _in_play := {} # handle -> [place, type], to make its behaviours again on a reload
var _area := NO_AREA
var _saves := {} # mod id -> its save
var _kept := {} # saves of mods that are not here now, written again as they were
var _waits: Array[Wait] = []
var _glides := Glides.new()
var _asked := {} # page -> the Asked waiting for its answer
var _button: Asked # the one waiting for a button; null
var _shots: Array[ZeptarShot] = [] # those in flight, of magic with a behaviour
var _placed := [] # the sounds with a place, while they are heard
var _errors := {} # script -> errors so far
var _running: ZeptarBehavior # the one being called, for the errors' logger
var _failures: Array = [] # [where, the behaviour running then], from the logger, to be counted after the call
var _slow_said_usec := -60_000_000
var _logger: Errors


class Wait:
	signal done
	var seconds: float


class Asked:
	signal answered(choice: int)


class Errors extends Logger:
	var scripts: Object

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		# (only noted here: the logger is told inside the failing call)
		if error_type == ERROR_TYPE_SCRIPT or file.begins_with("res://mods/"):
			scripts._failures.append(["%s:%d (%s): %s" % [file, line, function, rationale if rationale != "" else code],
					scripts._running])


# ---- Called by the game ----

func set_host(function: Callable) -> void:
	host = function


func add_mod(id: String, script: String) -> void:
	_mods[id] = script


func add_key(number: int, mod: String, key: String) -> void:
	_keys[number] = [mod, key]


## `area`: -1 for the shared lists
func add_behaviour(list: String, area: int, number: int, mod: String, script: String) -> void:
	_given.get_or_add(list, {}).get_or_add(area, {})[number] = [mod, script]


func start() -> void:
	_logger = Errors.new()
	_logger.scripts = self
	OS.add_logger(_logger)
	_make_behaviours()


## At the game's end: nothing of the mods' is left
func stop() -> void:
	OS.remove_logger(_logger)
	_logger = null
	_drop_behaviours()


func event(what: int, a := 0, b := 0, c := 0) -> Variant:
	var started := Time.get_ticks_usec()
	var answer: Variant = null
	match what:
		FRAME: _frame(a / 60.0)
		LOADED:
			host.call("player_moves_as_before")
			_tell(_lasting(), "on_loaded", [])
		AREA_ENTERED:
			_area = a
			_tell(_lasting(), "on_area_entered", [a])
		ITEM_USED: answer = _item_used(a, b)
		ITEM_PICKED_UP:
			_tell(_one(_of_item, a), "on_picked_up", [])
			_tell(_of_mod, "on_item_picked_up", [a])
		PLAYER_HURT: answer = _player_hurt(a)
		CREATURE_HURT: answer = _creature_hurt(a, b, c)
		CREATURE_KILLED:
			_tell(_of_creature.get(a, []), "on_death", [])
			_tell(_of_mod, "on_creature_killed", [ZeptarCreature.new(a)])
		CREATURE_SPAWNED:
			_in_play[a] = [b, c]
			_meet(a)
			_tell(_of_mod, "on_creature_spawned", [ZeptarCreature.new(a)])
		CREATURE_GONE:
			_of_creature.erase(a)
			_in_play.erase(a)
		CREATURE_CHOOSING:
			_tell(_of_mod, "on_creature_choosing", [ZeptarCreature.new(a)])
			_tell(_of_creature.get(a, []), "on_choose", []) # (its own has the last word)
		MAGIC_CAST: answer = _magic_cast(a, b)
		OBJECT_USED:
			_tell(_one(_of_object, a), "on_use", [])
			_tell(_of_mod, "on_object_used", [ZeptarObject.new(a)])
		KEY_PRESSED: _key_pressed(a)
		CREATURE_USED: answer = _creature_used(a, b)
		BUTTON_PRESSED: _button_pressed(a)
		SHOT_FIRED: _shot_fired(a, b)
		GEAR_CHANGED:
			_compare_worn()
			_tell(_of_mod, "on_equipped", [a, b, c])
		PAGE_ANSWERED:
			if _asked.has(a): # (else a plugin's, or of scripts loaded again since)
				var asked: Asked = _asked[a]
				_asked.erase(a)
				asked.answered.emit(b)
	_count_failures()
	_say_if_slow(Time.get_ticks_usec() - started)
	return answer


## Each mod's save as JSON ({"<mod>": {...}}), those of mods not here now as they were
func save_json() -> String:
	var all := _kept.duplicate()
	for id: String in _saves:
		if not _saves[id].is_empty():
			all[id] = _plain(_saves[id], id)
	return JSON.stringify(all) if not all.is_empty() else ""


## What save_json gave when the save was made ("": a new game). What was known of the game before is forgotten.
func load_json(text: String) -> void:
	_waits.clear()
	_glides.forget()
	_asked.clear()
	_button = null
	_of_creature.clear()
	_in_play.clear()
	for item: ZeptarItemBehavior in _of_item.values():
		item.is_worn = false # (the game tells of all that is on once more)
	_area = NO_AREA
	var all: Variant = JSON.parse_string(text) if text != "" else {}
	_kept = {}
	for id: String in _saves:
		_saves[id].clear() # (the same dictionaries: the behaviours have them)
	if not all is Dictionary:
		host.call("log", "what the mods kept in this save cannot be read")
		return
	for id: String in all:
		if _saves.has(id) and all[id] is Dictionary:
			_saves[id].merge(_whole_numbers(all[id]))
		else:
			_kept[id] = all[id]


## Every behaviour made again from its file, when a script changed; `save` is kept
func reload() -> void:
	_drop_behaviours() # (first: what holds a behaviour stops Godot reloading its script)
	_errors.clear()
	for path in _scripts():
		var script := ResourceLoader.load(path) as GDScript
		if script != null:
			script.source_code = FileAccess.get_file_as_string(path)
			if script.reload() != OK:
				host.call("log", "%s could not be reloaded: the one before stays" % path)
	_make_behaviours()
	for handle: int in _in_play:
		_meet(handle)
	_tell(_lasting(), "on_loaded", [])
	_compare_worn()
	_count_failures()


func follow(sound: ZeptarSound) -> void:
	sound.hear(_player)
	_placed.append(sound)


func wait(seconds: float) -> Signal:
	var waiting := Wait.new()
	waiting.seconds = seconds
	_waits.append(waiting)
	return waiting.done


## Moves an object to a place in so many seconds (ZeptarObject.move_to)
func glide(object: ZeptarObject, to: Vector3, turned: Variant, seconds: float) -> Signal:
	return _glides.begin(object, to, turned, seconds)


## The signal of a page's answer
func answer_of(page: int) -> Signal:
	_asked[page] = Asked.new()
	return _asked[page].answered


## The player's next button while the game stands still (ZeptarGame.next_button); "" when it cannot, or another waits for one
func next_button() -> String:
	if _button != null or host.call("hold_for_button") != true:
		return ""
	_button = Asked.new()
	return BUTTONS[await _button.answered]


func _button_pressed(button: int) -> void:
	var asked := _button
	_button = null # (first: a menu asks for the next one at once)
	if asked != null: # (else its scripts are gone: loaded again since)
		asked.answered.emit(button)


# ---- The behaviours ----

func _drop_behaviours() -> void:
	_waits.clear()
	_glides.forget()
	_asked.clear()
	_shots.clear()
	_button = null
	_of_mod.clear()
	_of_item.clear()
	_of_magic.clear()
	_of_object.clear()
	_of_creature.clear()


func _make_behaviours() -> void:
	for id: String in _mods:
		if not _saves.has(id):
			_saves[id] = {}
		if _mods[id] != "":
			var made := _made(id, _mods[id], ZeptarModBehavior) as ZeptarModBehavior
			if made != null:
				_of_mod.append(made)
		_add_story(id)
	var items: Dictionary = _given.get("item_types", {}).get(NO_AREA, {})
	for number: int in items:
		var made := _made(items[number][0], items[number][1], ZeptarItemBehavior) as ZeptarItemBehavior
		if made != null:
			made.item = number
			_of_item[number] = made
	var magics: Dictionary = _given.get("magic", {}).get(NO_AREA, {})
	for number: int in magics:
		var made := _made(magics[number][0], magics[number][1], ZeptarMagicBehavior) as ZeptarMagicBehavior
		if made != null:
			made.magic = number
			_of_magic[number] = made
	var objects: Dictionary = _given.get("objects", {})
	for area: int in objects:
		for number: int in objects[area]:
			var made := _made(objects[area][number][0], objects[area][number][1], ZeptarObjectBehavior) as ZeptarObjectBehavior
			if made != null:
				made.object = ZeptarObject.new(area * ZeptarObject.PLACES + number)
				_of_object[made.object.number] = made


# A creature in play gets its behaviours: its kind's in this area and its own
func _meet(handle: int) -> void:
	var made: Array[ZeptarCreatureBehavior] = []
	for given: Array in [_given_to("creature_types", _in_play[handle][1]), _given_to("creatures", _in_play[handle][0])]:
		var one: ZeptarCreatureBehavior = null if given.is_empty() \
				else _made(given[0], given[1], ZeptarCreatureBehavior) as ZeptarCreatureBehavior
		if one != null:
			one.creature = ZeptarCreature.new(handle)
			made.append(one)
	if not made.is_empty():
		_of_creature[handle] = made
		_tell(made, "on_spawn", [])


# [mod, script] of a record of this area's, or []
func _given_to(list: String, number: int) -> Array:
	return _given.get(list, {}).get(_area, {}).get(number, [])


func _made(mod: String, path: String, kind: GDScript) -> ZeptarBehavior:
	if _errors.get(path, 0) >= ERRORS_OFF:
		return null
	var script := (ResourceLoader.load(path, "Script") if ResourceLoader.exists(path) else null) as GDScript
	var made: Variant = script.new() if script != null and script.can_instantiate() else null
	if not is_instance_of(made, kind):
		_errors[path] = ERRORS_OFF # (said once, not for each creature)
		host.call("log", "%s: %s is not there, has errors or is not a %s: it does nothing" % [mod, path, kind.get_global_name()])
		return null
	_give(made, mod)
	return made


func _give(behaviour: ZeptarBehavior, mod: String) -> void:
	behaviour.game = _game
	behaviour.player = _player
	behaviour.save = _saves[mod]
	behaviour.mod_id = mod


# The mod's story.json, told by a behaviour like a script's
func _add_story(mod: String) -> void:
	var path := "res://mods/%s/story.json" % mod
	if not FileAccess.file_exists(path):
		return
	var file := StoryFile.of(FileAccess.get_file_as_string(path), StoryTeller.Words)
	for problem: String in file.problems:
		host.call("log", "%s: story.json: %s" % [mod, problem])
	var teller := StoryTeller.new()
	_give(teller, mod)
	teller.set_file(file)
	_of_mod.append(teller)


func _scripts() -> PackedStringArray:
	var paths := PackedStringArray()
	for path: String in _mods.values():
		if path != "" and not path in paths:
			paths.append(path)
	for areas: Dictionary in _given.values():
		for numbers: Dictionary in areas.values():
			for given: Array in numbers.values():
				if not given[1] in paths:
					paths.append(given[1])
	return paths


# Those that are there all the time: not creatures'
func _lasting() -> Array:
	return _of_mod + _of_item.values() + _of_magic.values() + _of_object.values()


func _one(from: Dictionary, key: int) -> Array:
	return [from[key]] if from.has(key) else []


# ---- What happens ----

func _frame(seconds: float) -> void:
	_placed = _placed.filter(func(sound: ZeptarSound) -> bool: return sound.is_heard())
	for sound: ZeptarSound in _placed:
		sound.hear(_player)
	for waiting in _waits.duplicate():
		waiting.seconds -= seconds
		if waiting.seconds <= 0.0 and waiting in _waits:
			_waits.erase(waiting)
			waiting.done.emit()
	_glides.frame(seconds)
	_tell(_of_mod, "on_frame", [seconds])
	_tell(_of_item.values(), "on_frame", [seconds])
	_tell(_of_magic.values(), "on_frame", [seconds])
	_shots = _shots.filter(func(shot: ZeptarShot) -> bool: return shot.is_flying())
	for shot: ZeptarShot in _shots.duplicate(): # (one may split in it)
		_tell(_one(_of_magic, shot.magic), "on_flight", [shot, seconds])
	for number: int in _of_object:
		if number / ZeptarObject.PLACES == _area:
			_tell([_of_object[number]], "on_frame", [seconds])
	for behaviours: Array in _of_creature.values():
		_tell(behaviours, "on_frame", [seconds])


func _key_pressed(number: int) -> void:
	var mod: String = _keys[number][0]
	_tell(_of_mod.filter(func(one: ZeptarModBehavior) -> bool: return one.mod_id == mod), "on_key_pressed", [_keys[number][1]])


# `result`: 1 it is used up, 2 it is not. What the scripts leave it as
func _item_used(item: int, result: int) -> int:
	var use := ZeptarUse.new()
	use.item = item
	use.used_up = result == 1
	_tell(_one(_of_item, item), "on_use", [use])
	_tell(_of_mod, "on_item_used", [use])
	return 1 if use.used_up else 2


# 0: a script has it that the game does nothing more
func _creature_used(handle: int, talks: int) -> int:
	var talk := ZeptarTalk.new()
	talk.creature = ZeptarCreature.new(handle)
	talk.game_talks = talks == 1
	_tell(_of_creature.get(handle, []), "on_use", [talk])
	_tell(_of_mod, "on_creature_used", [talk])
	return int(talk.game_talks)


func _magic_cast(magic: int, cost: int) -> int:
	var cast := ZeptarCast.new()
	cast.magic = magic
	cast.cost = cost
	_tell(_one(_of_magic, magic), "on_cast", [cast])
	_tell(_of_mod, "on_magic_cast", [cast])
	return cast.cost


# (after each change, not of the one thing: what goes from one hand to the other stays on)
func _compare_worn() -> void:
	if _of_item.is_empty():
		return
	var worn := _player.worn()
	for item: int in _of_item:
		var one: ZeptarItemBehavior = _of_item[item]
		if one.is_worn != (item in worn):
			one.is_worn = not one.is_worn
			_tell([one], "on_put_on" if one.is_worn else "on_taken_off", [])


func _shot_fired(handle: int, magic: int) -> void:
	var shot := ZeptarShot.new(handle, magic)
	follow_shot(shot)
	_tell(_one(_of_magic, magic), "on_shot", [shot])
	_tell(_of_mod, "on_magic_shot", [shot])


## Its magic's behaviour is told of its flight (none has one: nothing)
func follow_shot(shot: ZeptarShot) -> void:
	if _of_magic.has(shot.magic):
		_shots.append(shot)


func _player_hurt(damage: int) -> int:
	var hit := _hit(damage)
	var worn := []
	if not _of_item.is_empty():
		for item in _player.worn():
			for behaviour: ZeptarBehavior in _one(_of_item, item):
				if not behaviour in worn:
					worn.append(behaviour)
	_tell(worn, "on_player_hurt", [hit])
	_tell(_of_mod, "on_player_hurt", [hit])
	return hit.damage


func _creature_hurt(handle: int, damage: int, magic: int) -> int:
	var hit := _hit(damage)
	hit.creature = ZeptarCreature.new(handle)
	hit.magic = magic
	_tell(_one(_of_item, hit.weapon), "on_hit", [hit])
	_tell(_one(_of_magic, magic), "on_hit", [hit])
	_tell(_of_mod, "on_creature_hurt", [hit])
	_tell(_of_creature.get(handle, []), "on_hurt", [hit])
	return hit.damage


func _hit(damage: int) -> ZeptarHit:
	var hit := ZeptarHit.new()
	hit.damage = damage
	hit.weapon = _player.weapon()
	return hit


# Each behaviour's `method`, one at a time; one turned off is skipped
func _tell(behaviours: Array, method: String, args: Array) -> void:
	for behaviour: ZeptarBehavior in behaviours.duplicate():
		if _errors.get(behaviour.get_script().resource_path, 0) >= ERRORS_OFF:
			continue
		_running = behaviour
		behaviour.callv(method, args)
		_running = null
		if not _failures.is_empty(): # (before any jump back: one stopped for running too long stops the next too)
			host.call("resume")
		_count_failures()


# ---- Errors ----

func _count_failures() -> void:
	var failures := _failures
	_failures = []
	for failure: Array in failures:
		_failed(failure[0], failure[1])


# A script's error, while `running` was called (null: in none, as when a wait's signal resumed one)
func _failed(where: String, running: ZeptarBehavior) -> void:
	var path: String = running.get_script().resource_path if running != null else _script_of(where)
	if path == "":
		host.call("log", where)
		return
	var mod := path.trim_prefix("res://mods/").get_slice("/", 0)
	_errors[path] = _errors.get(path, 0) + 1
	host.call("log", "%s: %s" % [mod, where])
	if _errors[path] == ERRORS_OFF:
		host.call("log", "%s: %s is turned off after %d errors, until the game starts again" % [mod, path, ERRORS_OFF])
		host.call("notice", "%s: a script is turned off after %d errors (the log says why)" % [mod, ERRORS_OFF])


func _script_of(where: String) -> String:
	for path in _scripts():
		if where.begins_with(path + ":"):
			return path
	return ""


func _say_if_slow(usec: int) -> void:
	var now := Time.get_ticks_usec()
	if usec > SLOW_USEC and now - _slow_said_usec > 60_000_000:
		_slow_said_usec = now
		host.call("log", "the mods' scripts took %.1f ms at once (more than %d ms holds the game up)" % [usec / 1000.0, SLOW_USEC / 1000])


# ---- What a save keeps ----

# JSON's numbers are all floats: those that are whole come back as ints, as they most likely went in
func _whole_numbers(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if value == floorf(value) and absf(value) < 9.0e15 else value
		TYPE_ARRAY:
			return (value as Array).map(_whole_numbers)
		TYPE_DICTIONARY:
			var out := {}
			for key: Variant in value:
				out[key] = _whole_numbers(value[key])
			return out
	return value


# Only what a save keeps: numbers, text, true and false, and arrays and dictionaries of them
func _plain(value: Variant, mod: String) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME:
			return value
		TYPE_ARRAY:
			return (value as Array).map(func(v: Variant) -> Variant: return _plain(v, mod))
		TYPE_DICTIONARY:
			var out := {}
			for key: Variant in value:
				out[str(key)] = _plain(value[key], mod)
			return out
	host.call("log", "%s: its save has a %s, which a save cannot keep: left out" % [mod, type_string(typeof(value))])
	return null
