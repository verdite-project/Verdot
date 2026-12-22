## Zeptar's part of Verdot: the dock, and the mod's changes written when an area's scene is saved
@tool
extends "../game_editor.gd"

const Area := preload("area.gd")
const Dock := preload("dock.gd")

var _dock: Dock


func open(plugin: EditorPlugin) -> void:
	_dock = Dock.new()
	_dock.undo = plugin.get_undo_redo()
	plugin.add_control_to_dock(EditorPlugin.DOCK_SLOT_LEFT_UR, _dock)
	_dock.undo.history_changed.connect(_dock.count)


func close(plugin: EditorPlugin) -> void:
	_dock.game.stop()
	plugin.remove_control_from_docks(_dock)
	_dock.queue_free()


func scene_changed(root: Node) -> void:
	_dock.show_area(root as Area)


func scene_saved(path: String) -> void:
	var area := _dock.current_area()
	if area != null and area.scene_file_path == path:
		_dock.save_area(area)
