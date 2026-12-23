## Holyland's part of Verdot: the dock, and the mod's changes written when a map's scene is saved
@tool
extends "../game_editor.gd"

const Dock := preload("dock.gd")
const HolylandMap := preload("holyland_map.gd")
const OldScenes := preload("old_scenes.gd")
const ModFiles := preload("mod_files.gd")

var _dock: Dock


func open(plugin: EditorPlugin) -> void:
	OldScenes.rename_in()
	ModFiles.tidy()
	_dock = Dock.new()
	_dock.undo = plugin.get_undo_redo()
	plugin.add_control_to_dock(EditorPlugin.DOCK_SLOT_LEFT_UR, _dock)
	_dock.undo.history_changed.connect(_dock.count)


func close(plugin: EditorPlugin) -> void:
	_dock.game.stop()
	plugin.remove_control_from_docks(_dock)
	_dock.queue_free()


func scene_changed(root: Node) -> void:
	_dock.show_map(root as HolylandMap)


func resource_saved(resource: Resource) -> void:
	if resource is HolylandItem or resource is HolylandCreature or resource is HolylandMagic or resource is HolylandEffect:
		_dock.item_saved()


func scene_saved(path: String) -> void:
	var map := _dock.current_map()
	if map != null and map.scene_file_path == path:
		_dock.save_map(map)
