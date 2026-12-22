## Zeptar itself: where it and the disc are. The paths are the person's, not the project's: in the editor's settings.
@tool
extends RefCounted

const PROGRAM := "zeptar/program"
const DISC := "zeptar/disc"


static func path(setting: String) -> String:
	var settings := EditorInterface.get_editor_settings()
	return str(settings.get_setting(setting)) if settings.has_setting(setting) else ""


static func choose_path(setting: String, to: String) -> void:
	EditorInterface.get_editor_settings().set_setting(setting, to)


## What is missing before anything can run, "" when nothing is
static func missing() -> String:
	if not FileAccess.file_exists(path(PROGRAM)):
		return "Choose the Zeptar program (zeptar)."
	if not FileAccess.file_exists(path(DISC)):
		return "Choose your Shadow Tower disc image (.cue, .bin or .iso)."
	return ""
