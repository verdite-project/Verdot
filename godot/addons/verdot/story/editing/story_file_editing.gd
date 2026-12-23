## The mod's story.json while it is open in the Inspector: written whenever the story there is another
@tool
extends RefCounted

const Kit := preload("story_kit.gd")
const StoryFile := preload("../story_file.gd")
const StoryWhole := preload("story_whole.gd")

var _kit: Kit
var _story: StoryWhole # null: not opened yet
var _written := {}      # what the file has
var _at := 0            # when it was written


func _init(kit: Kit) -> void:
	_kit = kit


func path() -> String:
	return _kit.folder().path_join("story.json")


## The story, read again when the file was changed outside
func story() -> StoryWhole:
	if _story == null or _is_changed_outside():
		_story = _kit.script_of("").new()
		_story.resource_name = "Story"
		_story.take(_kit.read(path()))
		_note()
	return _story


## Writes it if it is another than the file's: what to tell whoever makes the mod, nothing when nothing was written
func save() -> PackedStringArray:
	if _story == null or _story.to_json() == _written:
		return []
	if _is_changed_outside():
		_written = _story.to_json() # (said once)
		return ["story.json was changed outside Verdot: press Story to see it. What you changed here since is not saved."]
	if not _kit.write(path(), _story.to_json()) or not _kit.make_mod():
		return ["%s cannot be written." % path()]
	_note()
	return StoryFile.of(FileAccess.get_file_as_string(path()), _kit.words()).problems


func _note() -> void:
	_written = _story.to_json()
	_at = _modified()


func _is_changed_outside() -> bool:
	return _modified() != _at


func _modified() -> int:
	return FileAccess.get_modified_time(path()) if FileAccess.file_exists(path()) else 0
