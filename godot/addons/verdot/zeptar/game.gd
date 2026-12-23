## Zeptar itself: where it and the disc are, taking areas from the disc, and starting it at a place in one
@tool
extends RefCounted

const AreaData := preload("area_data.gd")
const PROGRAM := "zeptar/program"
const DISC := "zeptar/disc"

## A line of the running game's log about mods (from another thread: connect deferred)
signal told(line: String)
signal stopped

var _thread: Thread
var _process := 0


## The paths are the person's, not the project's: in the editor's settings
static func path(setting: String) -> String:
	var settings := EditorInterface.get_editor_settings()
	return str(settings.get_setting(setting)) if settings.has_setting(setting) else ""


static func choose_path(setting: String, to: String) -> void:
	EditorInterface.get_editor_settings().set_setting(setting, to)


## What is missing before anything can run, "" when nothing is
static func missing() -> String:
	if not FileAccess.file_exists(path(PROGRAM)):
		return "Choose the Zeptar program (zeptar) in Setup."
	if not FileAccess.file_exists(path(DISC)):
		return "Choose your Shadow Tower disc image (.cue, .bin or .iso) in Setup."
	return ""


## [{area, title}], every area there is; [] with the problem in `problems`
static func areas(problems: PackedStringArray) -> Array:
	_forget_older_exports()
	if not FileAccess.file_exists(AreaData.CACHE + "/areas.json") and not _export("list", AreaData.CACHE, problems):
		return []
	return AreaData.areas()


## Takes an area from the disc, unless it was before
static func export_area(area: int, problems: PackedStringArray) -> bool:
	return AreaData.is_exported(area) or _export(str(area), AreaData.folder_of(area), problems)


# Another Zeptar may take more from the disc: what one before the chosen took is taken again
static func _forget_older_exports() -> void:
	var taken := FileAccess.get_modified_time(AreaData.CACHE + "/areas.json") if FileAccess.file_exists(AreaData.CACHE + "/areas.json") else 0
	if taken != 0 and FileAccess.file_exists(path(PROGRAM)) and FileAccess.get_modified_time(path(PROGRAM)) > taken:
		forget_exports()


## Forgets what was taken from the disc (another disc or program was chosen)
static func forget_exports() -> void:
	AreaData.forget_all()
	for name in DirAccess.get_directories_at(AreaData.CACHE):
		for file in ["area.json", "area.glb"]:
			DirAccess.remove_absolute("%s/%s/%s" % [AreaData.CACHE, name, file])
	DirAccess.remove_absolute(AreaData.CACHE + "/areas.json")


## Starts the game in an area (its number, or "my-mod/name") at a place (the game's space) with the mods in a folder; the one it started before is
## closed. The mods are on, those with scripts too: they are the person's own. `more`: other options. False when it did not start.
func play(area: Variant, eyes: Array, heading: int, mods: String, more: PackedStringArray = []) -> bool:
	stop()
	var arguments := PackedStringArray(["--disc", path(DISC), "--mods", ProjectSettings.globalize_path(mods), "--start", "st",
			"--skip-frontend", "--teleport-to", "%s:%d:%d:%d:%d" % [area, eyes[0], eyes[1], eyes[2], heading], "--watch-scripts"])
	arguments.append_array(more)
	_turn_on(mods)
	# settings like the person's own, but saves and the rest kept apart from theirs
	var before := OS.get_environment("ST_DATA_DIR")
	OS.set_environment("ST_DATA_DIR", _play_folder())
	var pipes := OS.execute_with_pipe(path(PROGRAM), arguments)
	if before == "":
		OS.unset_environment("ST_DATA_DIR")
	else:
		OS.set_environment("ST_DATA_DIR", before)
	if pipes.is_empty():
		return false
	_process = pipes.pid
	_thread = Thread.new()
	_thread.start(_listen.bind(pipes.stderr, pipes.stdio))
	return true


func is_running() -> bool:
	return _process != 0 and OS.is_process_running(_process)


## Closes the game, if this started one that still runs
func stop() -> void:
	if is_running():
		OS.kill(_process)
	_process = 0
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


# (its own thread) reads the game's log until it ends: a full pipe would hold the game up
func _listen(log_pipe: FileAccess, _stdio: FileAccess) -> void:
	while log_pipe.is_open() and log_pipe.get_error() == OK:
		var line := log_pipe.get_line()
		if line.begins_with("[mods]") or line.begins_with("[scripts]") or line.begins_with("[state] Teleport") or line.contains("cannot") or line.contains("error"):
			told.emit(line)
	stopped.emit()


static func _export(what: String, to: String, problems: PackedStringArray) -> bool:
	var need := missing()
	if need != "":
		problems.append(need)
		return false
	DirAccess.make_dir_recursive_absolute(to)
	_write_note()
	var output := []
	if OS.execute(path(PROGRAM), ["--disc", path(DISC), "--headless", "--area-export", "%s:%s" % [what,
			ProjectSettings.globalize_path(to)]], output, true) == 0:
		return true
	var lines := "\n".join(output).strip_edges().split("\n")
	problems.append("Zeptar could not read it from the disc: %s" % lines[-1])
	return false


# (a mod with scripts is off until its player turns it on: mods.json in the data folder)
static func _turn_on(mods: String) -> void:
	var on := {}
	for mod in DirAccess.get_directories_at(mods) if DirAccess.dir_exists_absolute(mods) else PackedStringArray():
		on[mod] = {"on": true}
	var file := FileAccess.open(_play_folder().path_join("mods.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(on))


static func _play_folder() -> String:
	var folder := ProjectSettings.globalize_path(AreaData.CACHE + "/play")
	DirAccess.make_dir_recursive_absolute(folder)
	var theirs := _data_folder().path_join("settings.ini")
	var ours := folder.path_join("settings.ini")
	if FileAccess.file_exists(theirs) and (not FileAccess.file_exists(ours)
			or FileAccess.get_modified_time(theirs) > FileAccess.get_modified_time(ours)):
		DirAccess.copy_absolute(theirs, ours)
	return folder


# Zeptar's own (its port/platform/data_dir.h)
static func _data_folder() -> String:
	if OS.get_environment("ST_DATA_DIR") != "":
		return OS.get_environment("ST_DATA_DIR")
	return OS.get_data_dir().path_join("zeptar")


static func _write_note() -> void:
	var file := FileAccess.open(AreaData.CACHE + "/DO NOT SHARE.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("These files are Shadow Tower's own data, made from your disc for the editor.\n"
				+ "Do not share them. Share the mod the editor makes: it holds only your changes.\n"
				+ "The editor makes them again when they are missing.\n")
