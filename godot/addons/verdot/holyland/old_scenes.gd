## Scenes made by an earlier Verdot name its scripts by the folders of that time: they are written again with today's.
## Nothing else in a file changes, and one that names no old folder is not touched.
@tool
extends RefCounted

const NOW := "res://addons/verdot/holyland/"
const PASSED_OVER := ["res://addons"]
## The folders Verdot kept Holyland's part in before each game had one of its own
const PARTS := ["actions", "api", "content", "own"]


## The files changed
static func rename_in(folder := "res://") -> PackedStringArray:
	var changed := PackedStringArray()
	for name in DirAccess.get_directories_at(folder): # (without those whose name starts with a dot)
		var path := folder.path_join(name)
		if not path in PASSED_OVER:
			changed.append_array(rename_in(path))
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["tscn", "tres"] and _rename(folder.path_join(name)):
			changed.append(folder.path_join(name))
	return changed


static func _rename(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	var renamed := _with_todays_folders(text)
	if renamed == text:
		return false
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null or not file.store_string(renamed):
		push_error("%s still names the plugin's old folder: it could not be written" % path)
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK


static func _with_todays_folders(text: String) -> String:
	text = text.replace("res://addons/holyland/", NOW) # (the plugin's name before Verdot)
	for part: String in PARTS:
		text = text.replace("res://addons/verdot/%s/" % part, NOW + part + "/")
	text = text.replace("res://addons/verdot/holyland_", NOW + "holyland_")
	if not DirAccess.dir_exists_absolute("res://samples"):
		text = text.replace("res://samples/", NOW + "samples/")
	return text
