## Zeptar's part of Verdot
@tool
extends "../game_editor.gd"

const Dock := preload("dock.gd")

var _dock: Dock


func open(plugin: EditorPlugin) -> void:
	_dock = Dock.new()
	plugin.add_control_to_dock(EditorPlugin.DOCK_SLOT_LEFT_UR, _dock)


func close(plugin: EditorPlugin) -> void:
	plugin.remove_control_from_docks(_dock)
	_dock.queue_free()
