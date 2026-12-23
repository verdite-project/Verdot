## The items, magic and kinds of creature the mod adds to the game's ("new" in its shared.json: Zeptar's docs/MODS.md, "New items",
## "New magic" and "New kinds of creature"). They have names, not numbers; the Inspector's choices need numbers, so there each name has
## one of its own, which is in no file.
@tool
extends RefCounted

const FIRST := 0x100000 # (the game's own numbers end before it)
const ITEMS := "item_types"
const CREATURES := "creature_types"
const MAGIC := "magic"
const FOLDERS := {ITEMS: "items/", CREATURES: "creatures/", MAGIC: "magic/"} # in the mod, for what is a kind's own
const PICTURES: Array[String] = ["icon.tim", "icon_wide.tim", "icon_small.tim", "icon_large.tim"] # as icon_file.gd's SIZES


## What the Inspector shows for a kind: a number is itself
static func to_choice(item: Variant) -> int:
	return FIRST + (item.hash() & (FIRST - 1)) if item is String else int(item)


## Back again: one of the mod's names, or a number of the game's
static func from_choice(choice: int, names: Array) -> Variant:
	for key: String in names:
		if to_choice(key) == choice:
			return key
	return choice


## The new kinds of a list in a file of changes: name -> its record with what it takes from another new one it is a copy of written
## out, so that `copy_of` is a number of the disc's. Those that are copies of another mod's are left out: `outside`.
static func written_out(changes: Dictionary, list: String) -> Dictionary:
	var given: Dictionary = changes.get("new", {}).get(list, {})
	var out := {}
	for key: String in given: # (one can only be a copy of one before it)
		var record: Dictionary = given[key]
		var like: Variant = record.get("copy_of", 0)
		if like is String and like.is_valid_int():
			like = int(like)
		if like is String:
			if not out.has(like):
				continue
			record = out[like].merged(record, true)
			like = out[like].copy_of
		if list != CREATURES or record.has("from_area"): # (a creature's kind is some area's)
			out[key] = record.merged({"copy_of": int(like)}, true)
	return out


## Those written by hand that the editor cannot show
static func outside(changes: Dictionary, list: String) -> Dictionary:
	var shown := written_out(changes, list)
	var given: Dictionary = changes.get("new", {}).get(list, {})
	var out := {}
	for key: String in given:
		if not shown.has(key):
			out[key] = given[key]
	return out


static func is_key(text: String) -> bool:
	const MOST := 48
	return text.length() <= MOST and RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(text) != null


## "Moon Blade" -> "moon_blade"; another when it is taken
static func key_for(title: String, taken: Array, otherwise := "kind") -> String:
	var key := RegEx.create_from_string("[^a-z0-9]+").sub(title.to_lower(), "_", true).trim_prefix("_").trim_suffix("_")
	if not is_key(key):
		key = otherwise
	var out := key
	var count := 2
	while taken.has(out):
		out = "%s_%d" % [key, count]
		count += 1
	return out


## The folder in the mod its own models and pictures are made into
static func folder_of(list: String, key: String) -> String:
	return FOLDERS[list] + key
