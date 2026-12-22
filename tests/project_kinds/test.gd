## Run in the editor by tools/project_kinds_test.py: a project's game is asked for, or known, and the other game's
## classes are not in the project. TEST_CHOOSE: the game to press the button of, "" none.
@tool
extends EditorPlugin

const Games := preload("res://addons/verdot/games.gd")

var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _settled()
	var game := OS.get_environment("TEST_GAME")
	var choose := OS.get_environment("TEST_CHOOSE")
	if choose != "":
		_check("a new project asks for its game", Games.chosen() == "" and _docks().size() == 1)
		(_docks()[0].find_child(choose, true, false) as Button).pressed.emit()
		await _settled()
	_check("the project is for %s" % game, Games.chosen() == game)
	_check("  and says so in project.godot", FileAccess.get_file_as_string("res://project.godot").contains('game="%s"' % game))
	_check("  it cannot be made another's", not Games.choose("zeptar" if game == "holyland" else "holyland"))
	_check("  it has one dock, that game's", _docks().size() == 1
			and (_docks()[0].get_script() as Script).resource_path == "res://addons/verdot/%s/dock.gd" % game)
	var classes := ProjectSettings.get_global_class_list().filter(func(entry: Dictionary) -> bool:
			return entry.path.begins_with("res://addons/verdot/"))
	_check("  and no other game's classes", classes.all(func(entry: Dictionary) -> bool:
			return entry.path.begins_with("res://addons/verdot/%s/" % game)))
	if game == "holyland":
		_check("  but its own", not classes.is_empty())
	print("%d failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _docks() -> Array[Node]:
	return EditorInterface.get_base_control().find_children("Verdot", "VBoxContainer", true, false)


func _settled() -> void:
	for i in 20:
		await get_tree().process_frame
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	_failed += 0 if ok else 1
	print("%s %s" % ["ok  " if ok else "FAIL", what])
