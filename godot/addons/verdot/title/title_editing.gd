## The mod's title.json while its title is open in the Inspector: written whenever the title there is another
@tool
extends RefCounted

const Kit := preload("../story/editing/story_kit.gd")
const ModTitle := preload("mod_title.gd")

var _kit: Kit        # (its mod's folder and files)
var _title: ModTitle # null: not opened yet
var _written := {}   # what the file has
var _at := 0         # when it was written


func _init(kit: Kit) -> void:
	_kit = kit


func path() -> String:
	return _kit.folder().path_join("title.json")


## The title, read again when the file was changed outside
func title() -> ModTitle:
	if _title == null or _modified() != _at:
		_title = ModTitle.new()
		_title.resource_name = "Title"
		_title.take(_kit.read(path()), _kit.folder())
		_note()
	return _title


## Writes it if it is another than the file's: what went wrong, nothing when nothing did
func save() -> PackedStringArray:
	if _title == null or _title.to_json(_kit.folder()) == _written:
		return []
	if _modified() != _at:
		_written = _title.to_json(_kit.folder()) # (said once)
		return ["title.json was changed outside Verdot: press Title to see it. What you changed here since is not saved."]
	if not _kit.make_mod():
		return ["%s cannot be written." % path()]
	for field: String in ["picture", "music"]:
		var problem := _bring_in(field)
		if problem != "":
			return [problem]
	var now := _title.to_json(_kit.folder())
	if now.is_empty() and FileAccess.file_exists(path()):
		DirAccess.remove_absolute(path())
	elif not now.is_empty() and not _kit.write(path(), now):
		return ["%s cannot be written." % path()]
	_note()
	return []


# A file from elsewhere in the project goes to the mod's folder, where the game reads it
func _bring_in(field: String) -> String:
	var from: String = ResourceUID.ensure_path(_title.get(field))
	if from == "" or from.begins_with(_kit.folder() + "/"):
		_title.set(field, from)
		return ""
	var to := _kit.folder().path_join(from.get_file())
	if FileAccess.file_exists(to) and FileAccess.get_md5(to) != FileAccess.get_md5(from):
		_title.set(field, "")
		return "The mod has another %s already: rename one of the two." % from.get_file()
	if DirAccess.copy_absolute(from, to) != OK:
		_title.set(field, "")
		return "%s cannot be copied into the mod." % from
	_title.set(field, to)
	return ""


func _note() -> void:
	_written = _title.to_json(_kit.folder())
	_at = _modified()


func _modified() -> int:
	return FileAccess.get_modified_time(path()) if FileAccess.file_exists(path()) else 0
