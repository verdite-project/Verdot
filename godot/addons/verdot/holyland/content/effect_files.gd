## The mod's effects (<mod>/effects/*.tres, HolylandEffect) as content.json's "effects" and "effect_changes" have them
## (content_files.gd writes the file).
@tool
extends RefCounted

const ModFiles := preload("../mod_files.gd")
const ContentFiles := preload("content_files.gd")
const ROOM := 3072 # (Effects::kMost in port/content/effects.hpp)
const LISTS := {"colours": 4, "colour_frames": 2}


static func folder() -> String:
	return ModFiles.folder().path_join("effects")


static func all() -> Array[HolylandEffect]:
	var out: Array[HolylandEffect] = []
	for file in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
		if file.ends_with(".tres"):
			var effect := ResourceLoader.load(folder().path_join(file), "", ResourceLoader.CACHE_MODE_REUSE) as HolylandEffect
			if effect != null:
				out.append(effect)
	return out


## Its name in the mod's files: the file's; of a change, the number of the game's it changes
static func id_of(effect: HolylandEffect) -> String:
	return str(effect.like) if effect.changes_the_game_s else effect.resource_path.get_file().get_basename()


## A new effect, saved: its path, "" with a note when it cannot be
static func make(typed_name: String, notes: PackedStringArray) -> String:
	var id := ContentFiles.id_from(typed_name)
	var path := "%s/%s.tres" % [folder(), id]
	if id == "":
		notes.append("An effect's name needs a letter: \"%s\" has none." % typed_name)
		return ""
	if FileAccess.file_exists(path):
		notes.append("There is an effect called %s already." % id)
		return ""
	return _save(HolylandEffect.new(), path, notes)


## A change to one of the game's effects: its path
static func make_change(game_s: int, notes: PackedStringArray) -> String:
	var path := "%s/change_%04d.tres" % [folder(), game_s]
	if FileAccess.file_exists(path):
		return path
	var effect := HolylandEffect.new()
	effect.like = game_s
	effect.changes_the_game_s = true
	return _save(effect, path, notes)


## Into `content` ("effects", "effect_changes"); what is wrong goes in `notes`
static func put_in(content: Dictionary, notes: PackedStringArray) -> void:
	var effects := {}
	var changes := {}
	for one in all():
		for list: String in LISTS:
			var size: int = one.get(list).size()
			if size != 0 and size != LISTS[list]:
				notes.append("%s: %s is %d of them, or none: it is left out." % [id_of(one), list, LISTS[list]])
		if one.then.size() > HolylandEffect.FOLLOWERS:
			notes.append("%s: it sets off %d effects of its own at most: they are left out." % [id_of(one), HolylandEffect.FOLLOWERS])
		for next: HolylandEffect in one.then + ([one.on_end] as Array[HolylandEffect]):
			if next != null and not next.resource_path.begins_with(folder() + "/"):
				notes.append("%s: an effect that follows it is not one of the mod's (in %s)." % [id_of(one), folder()])
		if one.changes_the_game_s:
			changes[id_of(one)] = one.fields(id_of)
			continue
		if ContentFiles.id_from(id_of(one)) != id_of(one):
			notes.append("%s: the game takes only small letters, digits and _ in an effect's file name." % id_of(one))
		effects[id_of(one)] = one.fields(id_of)
	if effects.size() > ROOM:
		notes.append("The game has room for %d effects of the mods', and this mod has %d: those after the first %d by name are left out." % [ROOM, effects.size(), ROOM])
	if not effects.is_empty():
		content["effects"] = effects
	if not changes.is_empty():
		content["effect_changes"] = changes


static func _save(effect: HolylandEffect, path: String, notes: PackedStringArray) -> String:
	DirAccess.make_dir_recursive_absolute(folder())
	var error := ResourceSaver.save(effect, path)
	if error != OK:
		notes.append("%s cannot be written: %s" % [path, error_string(error)])
		return ""
	return path
