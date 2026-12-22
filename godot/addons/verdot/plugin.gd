## Verdot, the Verdite Project's mod editor: opens the part made for the project's game, or asks for the game first
@tool
extends EditorPlugin

const ChooseGame := preload("choose_game.gd")
const GameEditor := preload("game_editor.gd")
const Games := preload("games.gd")

var _ask: ChooseGame
var _editor: GameEditor


func _enter_tree() -> void:
	scene_changed.connect(func(root: Node) -> void: if _editor: _editor.scene_changed(root))
	scene_saved.connect(func(path: String) -> void: if _editor: _editor.scene_saved(path))
	resource_saved.connect(func(resource: Resource) -> void: if _editor: _editor.resource_saved(resource))
	Games.adopt_older_project()
	if Games.chosen() == "":
		_ask = ChooseGame.new()
		_ask.chosen.connect(_choose)
		add_control_to_dock(DOCK_SLOT_LEFT_UR, _ask)
	else:
		_open()


func _exit_tree() -> void:
	_close_question()
	if _editor:
		_editor.close(self)
		_editor = null


func _choose(game: String) -> void:
	if not Games.choose(game):
		push_error("Verdot: project.godot cannot be written, so the project has no game yet")
		return
	_close_question.call_deferred() # (its button is what called this)
	_open.call_deferred()


func _open() -> void:
	if Games.keep_out_others():
		_scan_again()
	_editor = load(Games.editor_script(Games.chosen())).new()
	_editor.open(self)


# (Godot passes over a scan asked for while it does another, as it does when the project opens)
func _scan_again() -> void:
	var files := EditorInterface.get_resource_filesystem()
	await get_tree().process_frame
	while files.is_scanning():
		await get_tree().process_frame
	files.scan_sources() # (scan() keeps the classes of a folder that is left alone from now on)


func _close_question() -> void:
	if _ask:
		remove_control_from_docks(_ask)
		_ask.queue_free()
		_ask = null
