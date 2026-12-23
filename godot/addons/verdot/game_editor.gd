## One game's part of Verdot: what a project for that game has in the editor. Each game has its own, in its own folder
## (games.gd), and shares nothing with the others' but this interface and what all stories have in common (story/). The plugin calls it.
@tool
@abstract
extends RefCounted


## The project opened (or was just made one for this game): add docks and the rest to `plugin`
@abstract func open(plugin: EditorPlugin) -> void

## The plugin is turned off or the editor closes: take away what open() added
@abstract func close(plugin: EditorPlugin) -> void


## Another scene is shown; null when there is none
func scene_changed(_root: Node) -> void:
	pass


func scene_saved(_path: String) -> void:
	pass


func resource_saved(_resource: Resource) -> void:
	pass
