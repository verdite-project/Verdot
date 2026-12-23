## The mod's story.json while it is open in the Inspector: written whenever the story there is another
@tool
extends RefCounted

const AreaChanges := preload("../area_changes.gd")
const ModFiles := preload("../mod_files.gd")
const StoryFile := preload("../api/story_file.gd")

var _story: ZeptarStory # null: not opened yet
var _written := {}      # what the file has
var _at := 0            # when it was written


static func path() -> String:
	return ModFiles.folder().path_join("story.json")


## The story, read again when the file was changed outside
func story() -> ZeptarStory:
	if _story == null or _is_changed_outside():
		_story = ZeptarStory.new()
		_story.resource_name = "Story"
		_story.take(AreaChanges.read(path()))
		_note()
	return _story


## Writes it if it is another than the file's: what to tell whoever makes the mod, nothing when nothing was written
func save() -> PackedStringArray:
	if _story == null or _story.to_json() == _written:
		return []
	if _is_changed_outside():
		_written = _story.to_json() # (said once)
		return ["story.json was changed outside Verdot: press Story to see it. What you changed here since is not saved."]
	if not AreaChanges.write(path(), _story.to_json()) or not (ModFiles.exists() or ModFiles.set_details({})):
		return ["%s cannot be written." % path()]
	_note()
	return StoryFile.of(FileAccess.get_file_as_string(path())).problems


func _note() -> void:
	_written = _story.to_json()
	_at = _modified()


func _is_changed_outside() -> bool:
	return _modified() != _at


static func _modified() -> int:
	return FileAccess.get_modified_time(path()) if FileAccess.file_exists(path()) else 0
