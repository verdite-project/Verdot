## The mod's settings and keys in the dock's Mod tab: what the player finds on Zeptar's Mods page and Key Bindings, as
## mod.json has them ("settings", "keys"; Zeptar's docs/MODS.md). Nothing is written here: the dock takes `made()`.
@tool
extends VBoxContainer

const TYPES: Array[String] = ["toggle", "choice", "number"]
const MOST_NUMBER := 1_000_000
const MOST_KEYS := 16

## Changed here since show_details
var changed := false

var _settings := VBoxContainer.new()
var _keys := VBoxContainer.new()


# One setting or key: its lines, and the entry it came from, whose other values are kept
class Entry extends VBoxContainer:
	var from := {}
	var boxes := {} # name in mod.json -> LineEdit
	var type: OptionButton # null: a key

	func text(named: String) -> String:
		return boxes[named].text.strip_edges()


func _init() -> void:
	_add_part("Settings", _settings, "Add Setting", func() -> void: _add_setting({"key": _new_key(_settings, "setting"), "type": "toggle", "default": 0}))
	_add_part("Keys", _keys, "Add Key", func() -> void: _add_key({"key": _new_key(_keys, "key"), "default": ""}))


## Shows what a mod.json has
func show_details(details: Dictionary) -> void:
	for list: VBoxContainer in [_settings, _keys]:
		for entry in list.get_children():
			list.remove_child(entry)
			entry.queue_free()
	for setting: Variant in _list(details.get("settings")):
		_add_setting(setting)
	for key: Variant in _list(details.get("keys")):
		_add_key(key)
	changed = false


## {"settings": [...], "keys": [...]}, as they are for mod.json
func made() -> Dictionary:
	return {"settings": _settings.get_children().map(_setting_of), "keys": _keys.get_children().map(_key_of)}


## What Zeptar would leave out, a line each
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var all := made()
	for what: String in all:
		var before := []
		for entry: Dictionary in all[what]:
			var problem := _problem(entry, what == "settings", before)
			if problem != "":
				out.append("%s \"%s\": %s" % ["Setting" if what == "settings" else "Key", entry.key, problem])
			before.append(entry.key)
	if all.keys.size() > MOST_KEYS:
		out.append("There are %d keys: Zeptar has %d for all mods together." % [all.keys.size(), MOST_KEYS])
	return out


static func _problem(entry: Dictionary, is_setting: bool, before: Array) -> String:
	if RegEx.create_from_string("^[A-Za-z0-9_-]{1,40}$").search(entry.key) == null:
		return "its name in scripts is letters, digits, _ and -, at most 40"
	if entry.key in before:
		return "there is one already"
	if is_setting and entry.type == "choice" and entry.choices.is_empty():
		return "it has no choices"
	if is_setting and entry.type == "number" and entry.max <= entry.min:
		return "its most is not over its least"
	return ""


# ---- The lines ----

func _add_part(title: String, list: VBoxContainer, add: String, pressed: Callable) -> void:
	var label := Label.new()
	label.text = title
	add_child(label)
	add_child(list)
	var button := Button.new()
	button.text = add
	button.pressed.connect(func() -> void:
		pressed.call()
		changed = true)
	add_child(button)


func _add_setting(from: Dictionary) -> void:
	var entry := _entry(_settings, from)
	entry.type = OptionButton.new()
	for type in TYPES:
		entry.type.add_item(type.capitalize())
	entry.type.selected = maxi(TYPES.find(from.get("type", "")), 0)
	_line(entry, "Type", entry.type)
	_box(entry, "choices", "Choices", ", ".join(_list_of_texts(from.get("choices"))), "Their words, with commas between")
	_box(entry, "min", "Least", _number_text(from.get("min", 0)))
	_box(entry, "max", "Most", _number_text(from.get("max", 100)))
	_box(entry, "step", "Step", _number_text(from.get("step", 1)))
	_box(entry, "default", "At First", _number_text(from.get("default", 0)), "A toggle's 0 or 1, a choice's place from 0, or a number")
	_box(entry, "help", "Help", str(from.get("help", "")), "Beside the setting on the Mods page")
	var fit := func(_type: int) -> void: _show_lines(entry)
	entry.type.item_selected.connect(fit)
	entry.type.item_selected.connect(func(_type: int) -> void: changed = true)
	_show_lines(entry)


func _add_key(from: Dictionary) -> void:
	_box(_entry(_keys, from), "default", "At First", str(from.get("default", "")), "As in settings.ini: B, or B, Pad y")


# With what both have: the name in scripts, the label, and a way to take it out
func _entry(list: VBoxContainer, from: Dictionary) -> Entry:
	var entry := Entry.new()
	entry.from = from
	entry.add_child(HSeparator.new())
	list.add_child(entry)
	_box(entry, "key", "Name in Scripts", str(from.get("key", "")), "setting(\"speed\"), key_held(\"open\")")
	_box(entry, "label", "Shown As", str(from.get("label", "")))
	var remove := Button.new()
	remove.text = "Remove"
	remove.pressed.connect(func() -> void:
		list.remove_child(entry)
		entry.queue_free()
		changed = true)
	entry.get_child(1).add_child(remove)
	return entry


func _box(entry: Entry, named: String, title: String, text: String, tip := "") -> void:
	var box := LineEdit.new()
	box.text = text
	box.tooltip_text = tip
	box.text_changed.connect(func(_to: String) -> void: changed = true)
	entry.boxes[named] = box
	_line(entry, title, box)


func _line(entry: Entry, title: String, control: Control) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 120
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(label)
	line.add_child(control)
	entry.add_child(line)


# Only the lines the type has
func _show_lines(entry: Entry) -> void:
	var type := TYPES[entry.type.selected]
	entry.boxes.choices.get_parent().visible = type == "choice"
	for named: String in ["min", "max", "step"]:
		entry.boxes[named].get_parent().visible = type == "number"


# ---- To and from mod.json ----

static func _setting_of(entry: Entry) -> Dictionary:
	var out := entry.from.duplicate()
	for named: String in ["choices", "min", "max", "step"]:
		out.erase(named)
	var type := TYPES[entry.type.selected]
	out.merge({"key": entry.text("key"), "label": entry.text("label"), "help": entry.text("help"), "type": type}, true)
	var least := 0
	var most := 1
	if type == "choice":
		out.choices = Array(entry.text("choices").split(",", false)).map(func(one: String) -> String: return one.strip_edges())
		most = maxi(out.choices.size() - 1, 0)
	elif type == "number":
		least = _number(entry.text("min"))
		most = _number(entry.text("max"))
		out.merge({"min": least, "max": most, "step": maxi(_number(entry.text("step")), 1)})
	out.default = clampi(_number(entry.text("default")), least, maxi(least, most))
	return out


static func _key_of(entry: Entry) -> Dictionary:
	return entry.from.merged({"key": entry.text("key"), "label": entry.text("label"), "default": entry.text("default")}, true)


static func _number(text: String) -> int:
	return clampi(text.to_int(), -MOST_NUMBER, MOST_NUMBER)


# (JSON's numbers are floats, and a toggle may say true)
static func _number_text(value: Variant) -> String:
	return str(int(value)) if value is float or value is int or value is bool else "0"


static func _list(value: Variant) -> Array:
	return value.filter(func(one: Variant) -> bool: return one is Dictionary) if value is Array else []


static func _list_of_texts(value: Variant) -> PackedStringArray:
	return PackedStringArray(value.filter(func(one: Variant) -> bool: return one is String)) if value is Array else PackedStringArray()


static func _new_key(list: VBoxContainer, start: String) -> String:
	var taken := list.get_children().map(func(entry: Entry) -> String: return entry.text("key"))
	var number := 1
	while "%s_%d" % [start, number] in taken:
		number += 1
	return "%s_%d" % [start, number]
