## The Verdot dock of a Zeptar project: which areas there are, what to add to the one open, playing it, and the mod
@tool
extends VBoxContainer

const Area := preload("area.gd")
const AreaChanges := preload("area_changes.gd")
const AreaData := preload("area_data.gd")
const BehaviourFiles := preload("behaviour_files.gd")
const Game := preload("game.gd")
const LightPlace := preload("light_place.gd")
const MadeModels := preload("models/made_models.gd")
const MapFile := preload("map_making/map_file.gd")
const ModFiles := preload("mod_files.gd")
const NewKinds := preload("new_kinds.gd")
const ModOptions := preload("mod_options.gd")
const MapPiece := preload("map_piece.gd")
const Record := preload("record.gd")
const SharedKinds := preload("shared_kinds.gd")
const StoryFileEditing := preload("../story/editing/story_file_editing.gd")
const StoryKit := preload("story/kit.gd")
const TitleEditing := preload("../title/title_editing.gd")
const Space := preload("space.gd")
const STORY_SAVED_EVERY_S := 1.0
const SCENES := "res://maps" # (git-ignored: where everything stands is the game's data)
const SHARED_LINE := "Items and Kinds (All Areas)"
const MOST_AREAS := 152 # (what Zeptar has room for, those of all mods together)
const REACH := 30.0          # how far ahead of the camera a new thing is put at most, and where there is no wall

var undo: EditorUndoRedoManager
var game := Game.new()
## The mod's settings and keys, in the Mod tab
var options := ModOptions.new()

var story := StoryFileEditing.new(StoryKit.new())
var title := TitleEditing.new(StoryKit.new())

var _areas := ItemList.new()
var _filter := LineEdit.new()
var _area_part := VBoxContainer.new()
var _new_item := Button.new() # (the shared kinds' part)
var _new_magic := Button.new()
var _walked := CheckBox.new()
var _map_edit := CheckBox.new()
var _invincible := CheckBox.new()
var _what := OptionButton.new()
var _counts := Label.new()
var _said := RichTextLabel.new()
var _all_areas := []


func _init() -> void:
	name = "Verdot"
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(tabs)
	for tab: Control in [_areas_tab(), _mod_tab(), _setup_tab()]:
		tabs.add_child(tab)
	_said.custom_minimum_size.y = 90
	_said.scroll_following = true
	_said.selection_enabled = true
	add_child(_said)
	game.told.connect(say, CONNECT_DEFERRED)
	game.stopped.connect(_game_stopped, CONNECT_DEFERRED)
	var story_timer := Timer.new()
	story_timer.wait_time = STORY_SAVED_EVERY_S
	story_timer.autostart = true
	story_timer.timeout.connect(save_story)
	story_timer.timeout.connect(save_title)
	add_child(story_timer)


func _ready() -> void:
	list_areas()
	show_area(null)


func say(line: String) -> void:
	_said.append_text(line.replace("[", "[lb]") + "\n")


## The area in the editor now, null when the scene is something else
func current_area() -> Area:
	return EditorInterface.get_edited_scene_root() as Area


## (the plugin, when another scene is shown)
func show_area(area: Area) -> void:
	_area_part.visible = area != null and area.number != AreaData.SHARED and area.area_data().problem == ""
	_new_item.visible = area != null and area.number == AreaData.SHARED and area.area_data().problem == ""
	_new_magic.visible = _new_item.visible
	_what.clear()
	if _area_part.visible:
		_walked.set_pressed_no_signal(area.show_walked)
		_map_edit.set_pressed_no_signal(area.is_map_edited())
		_list_kinds(area)
		count()


## How much of the game's room the area uses
func count() -> void:
	var area := current_area()
	if area == null or not _area_part.visible:
		return
	var data := area.area_data()
	var parts := PackedStringArray()
	var full := false
	for list in AreaData.PLACED_LISTS:
		var now := area.records().filter(func(record: Record) -> bool:
				return record.list == list and record.index < data.room(list)).size()
		parts.append("%s %d of %d" % [Area.FOLDERS[list], now, data.room(list)])
		full = full or now > data.room(list)
	_counts.text = "\n".join(parts)
	_counts.modulate = Color.TOMATO if full else Color.WHITE


## Opens an area: taken from the disc the first time, with the mod's changes to it
func open_area(id: Variant) -> void: # (its number, or the name of one of the mod's own)
	var path := "%s/%s/%s.tscn" % [SCENES, ModFiles.AREAS, id] if id is String \
			else "%s/%03d.tscn" % [SCENES, id] if id != AreaData.SHARED else SCENES + "/items_and_objects.tscn"
	if not EditorInterface.get_open_scenes().has(path) and not _make_scene(id, path):
		return
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("3D")


## (the plugin, when the scene was saved) writes the mod's changes to the area
func save_area(area: Area) -> void:
	if area.area_data().problem != "":
		say("%s: the changes were not saved: %s" % [area.name, area.area_data().problem])
		return
	var notes := PackedStringArray()
	var file := ModFiles.area_file(area.id())
	var changes := AreaChanges.with_the_rest(AreaChanges.of_scene(area, notes), AreaChanges.read(file), area.kinds_known)
	for note in notes:
		say(note)
	if not AreaChanges.write(file, changes):
		say("%s cannot be written: the changes were not saved." % file)
	elif changes.is_empty():
		_make_models()
		say("%s: as on the disc, so there is nothing to save." % area.name)
	elif not ModFiles.exists() and not ModFiles.set_details({}):
		say("%s/mod.json cannot be written." % ModFiles.folder())
	else:
		area.kinds_known = AreaChanges.kinds_in(changes)
		_make_models()
		say("Saved the changes to %s." % file)


# (also when nothing was changed here: the glTF files may have been)
func _make_models() -> void:
	var notes := PackedStringArray()
	MadeModels.update(notes)
	for note in notes:
		say(note)


# ---- Areas -----------------------------------------------------------------------------------------------------------

func _areas_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "Areas"
	_filter.placeholder_text = "Filter Areas"
	_filter.clear_button_enabled = true
	_filter.text_changed.connect(func(_text: String) -> void: _fill_areas())
	tab.add_child(_filter)
	_areas.size_flags_vertical = SIZE_EXPAND_FILL
	_areas.item_activated.connect(func(item: int) -> void: open_area(_areas.get_item_metadata(item)))
	tab.add_child(_areas)
	var open := HBoxContainer.new()
	open.add_child(_button("Open", _open_chosen))
	var add_area := _button("New Area...", _choose_map)
	add_area.tooltip_text = "Adds an area to the game, with a map made from a glTF file"
	open.add_child(add_area)
	var add_empty := _button("New Empty Area", new_area.bind(""))
	add_empty.tooltip_text = "Adds an area to the game without a map, for pieces copied from the game's areas"
	open.add_child(add_empty)
	tab.add_child(open)
	var behaviour := _button("Behaviour", edit_behaviour)
	behaviour.tooltip_text = "Opens the selected creature's, object's or item's script, made first when it has none"
	tab.add_child(behaviour)
	_new_item.text = "New Item"
	_new_item.tooltip_text = "Adds an item to the game that starts as the selected one, or as the first"
	_new_item.pressed.connect(func() -> void: add_kind(current_area(), _selected_kind(current_area(), NewKinds.ITEMS)))
	tab.add_child(_new_item)
	_new_magic.text = "New Magic"
	_new_magic.tooltip_text = "Adds magic to the game that starts as the selected one, or as the first. A ring says under Gives New Magic that it gives it."
	_new_magic.pressed.connect(func() -> void: add_kind(current_area(), _selected_kind(current_area(), NewKinds.MAGIC)))
	tab.add_child(_new_magic)
	tab.add_child(_area_part)
	_area_part.add_child(HSeparator.new())
	_walked.text = "Show Collision"
	_walked.toggled.connect(func(shown: bool) -> void:
		if current_area() != null:
			current_area().show_walked = shown)
	_area_part.add_child(_walked)
	var add := HBoxContainer.new()
	_what.size_flags_horizontal = SIZE_EXPAND_FILL
	_what.clip_text = true
	add.add_child(_what)
	add.add_child(_button("Add", func() -> void:
		if current_area() != null and _what.selected >= 0:
			add_record(current_area(), _what.get_selected_metadata(), _ahead(current_area()))))
	_area_part.add_child(add)
	var borrow := _button("Add Creature From Area...", _choose_creature)
	borrow.tooltip_text = "Adds a creature of another area's, with its model and what it can do"
	_area_part.add_child(borrow)
	_map_edit.text = "Edit Map"
	_map_edit.tooltip_text = "The pieces the area's map is made of can be picked, moved, turned, copied and deleted. Copies can be pasted in another area's scene."
	_map_edit.toggled.connect(func(on: bool) -> void:
		if current_area() != null:
			current_area().let_map_be_edited(on))
	_area_part.add_child(_map_edit)
	_area_part.add_child(_button("Add Map Piece From File...", func() -> void:
		_choose_file(EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf ; glTF files"], func(file: String) -> void:
			if current_area() != null:
				add_piece(current_area(), ProjectSettings.localize_path(file), _ahead(current_area())))))
	var light := _button("Add Light", func() -> void:
		if current_area() != null:
			add_light(current_area(), _ahead(current_area())))
	light.tooltip_text = "Adds a place where the light is another than in the rest of the area"
	_area_part.add_child(light)
	_area_part.add_child(_counts)
	_invincible.text = "Invincible"
	_invincible.tooltip_text = "Creatures cannot hurt the player in Play Here"
	_invincible.button_pressed = true
	_area_part.add_child(_invincible)
	var play := _button("Play Here", play_here)
	play.tooltip_text = "Saves the area and starts Zeptar where the view is, again if it is running"
	_area_part.add_child(play)
	var begin := _button("Begin Here", begin_here)
	begin.tooltip_text = "A new game with the mod begins where the view is"
	_area_part.add_child(begin)
	return tab


## Lists the disc's areas again
func list_areas() -> void:
	var problems := PackedStringArray()
	_all_areas = Game.areas(problems)
	for problem in problems:
		say(problem)
	_fill_areas()


func _fill_areas() -> void:
	_areas.clear()
	if not _all_areas.is_empty() and (_filter.text == "" or SHARED_LINE.containsn(_filter.text)):
		_areas.set_item_metadata(_areas.add_item(SHARED_LINE), AreaData.SHARED)
	for area: Dictionary in _all_areas + AreaChanges.own_areas():
		var line := ("%s  (%s)" % [String(area.title).capitalize(), area.area]) if area.area is String \
				else "%02d  %s" % [area.area, String(area.title).capitalize()]
		if _filter.text == "" or line.containsn(_filter.text):
			_areas.set_item_metadata(_areas.add_item(line), area.area if area.area is String else int(area.area))


func _open_chosen() -> void:
	var chosen := _areas.get_selected_items()
	if not chosen.is_empty():
		open_area(_areas.get_item_metadata(chosen[0]))


func _choose_map() -> void:
	_choose_file(EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf ; glTF files"], func(file: String) -> void:
			new_area(ProjectSettings.localize_path(file)))


## Adds an area to the mod with a glTF file of the project's as its map ("": without one yet), and opens it. It is named
## after the file. Its name, or "", and said why, when it cannot be.
func new_area(map_file: String) -> String:
	var taken := AreaChanges.own_areas().map(func(area: Dictionary) -> Variant: return area.area)
	var problem := _why_no_map(map_file) if map_file != "" else ""
	if problem != "":
		say(problem)
		return ""
	if taken.size() >= MOST_AREAS:
		say("The mod has %d areas of its own already: the game has no room for another." % taken.size())
		return ""
	var key := NewKinds.key_for(map_file.get_file().get_basename(), taken, "area")
	var start: Vector3 = MapFile.of(map_file).floor_near_middle() if map_file != "" else MapFile.ORIGIN
	var changes := {"format": 1, "new_area": {"name": "NEW AREA", "map_file": map_file, "light": "tower", "sounds": 17, "music": 17,
			"start": {"position": Space.position_to_game(start), "heading": 0}}}
	if not AreaChanges.write(ModFiles.area_file(key), changes) or not (ModFiles.exists() or ModFiles.set_details({})):
		say("%s cannot be written." % ModFiles.area_file(key))
		return ""
	_make_models()
	_fill_areas()
	open_area(key)
	say("%s is new. What players see it called, its light, sounds and music are in the Inspector; the player comes in at Start." % key)
	return key


func _make_scene(id: Variant, path: String) -> bool:
	var problems := PackedStringArray()
	var changes := AreaChanges.read(ModFiles.area_file(id))
	var number: int = id if id is int else AreaData.NEW
	for needed: int in [maxi(number, 0)] + AreaChanges.areas_used(changes):
		if not Game.export_area(needed, problems):
			say(problems[0])
			return false
	var root := AreaChanges.scene_of(id, changes)
	if root == null:
		say(AreaData.of(number).problem)
		return false
	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error == OK:
		error = ResourceSaver.save(scene, path)
	if error != OK:
		say("%s cannot be written: %s" % [path, error_string(error)])
	return error == OK


# ---- Adding things ---------------------------------------------------------------------------------------------------

# A new thing is a copy of one the area has, if there is any: its fields are then as the game has them for such a thing
func _list_kinds(area: Area) -> void:
	var data := area.area_data()
	var others := {"creatures": area.creature_kinds(), "objects": SharedKinds.own_objects() + (data.modelled("object") if area.own else [])}
	for list: String in others:
		var kinds := data.first_with(list, "type")
		for type: int in kinds:
			_add_choice("%s: %s" % [list.trim_suffix("s").capitalize(), data.name_of(list, data.record(list, kinds[type]))],
					{"list": list, "of": kinds[type], "values": {}})
		for type: Variant in others[list]: # (a new kind has a name)
			if not kinds.has(type):
				var title := area.creature_title(type) if list == "creatures" else "Object %s" % type
				_add_choice("%s: %s" % [list.trim_suffix("s").capitalize(), title], {"list": list, "of": Record.ADDED, "values": {"type": type}})
	var like: int = (data.first_with("items", "item").values() + [Record.ADDED])[0]
	for item: Variant in SharedKinds.named_items(data):
		_add_choice("Item: %s (%s)" % [SharedKinds.item_name(data, item), item], {"list": "items", "of": like, "values": {"item": item}})


func _add_choice(text: String, choice: Dictionary) -> void:
	_what.add_item(text)
	_what.set_item_metadata(-1, choice)


## Adds a copy of a thing of the area's at a place in Godot's space, with undo. `choice`: {list, of, values}
func add_record(area: Area, choice: Dictionary, at: Vector3) -> Record:
	var record := Record.new()
	record.set_up_added(area.area_data(), choice.list, choice.of)
	record.take(area.area_data(), choice.values)
	record.position = at
	var folder := area.folder(choice.list)
	_add_node(area, folder, record, record.name.trim_prefix("New "))
	return record


## Adds a place with a light of its own, with undo
func add_light(area: Area, at: Vector3) -> LightPlace:
	var place := LightPlace.new()
	place.name = "Light"
	place.position = at
	_add_node(area, area, place, "Light")
	return place


## Adds a glTF file's map to the area, with undo. Null, and said why, when it cannot be.
func add_piece(area: Area, map_file: String, at: Vector3) -> MapPiece:
	var problem := _why_no_map(map_file)
	if problem != "":
		say(problem)
		return null
	var piece := MapPiece.new()
	piece.name = map_file.get_file().get_basename().capitalize()
	piece.map_file = map_file
	piece.position = Space.on_cells(at)
	_add_node(area, area, piece, piece.name)
	return piece


# Why a file cannot be a map of the mod's, "" when it can
func _why_no_map(map_file: String) -> String:
	if not map_file.begins_with("res://"):
		return "Put %s in the project's folder first: the area's map is made from it again when it changes." % map_file.get_file()
	return MapFile.of(map_file).problem


func _add_node(area: Area, parent: Node, node: Node3D, called: String) -> void:
	undo.create_action("Add %s" % called, UndoRedo.MERGE_DISABLE, area)
	undo.add_do_method(parent, "add_child", node, true)
	undo.add_do_property(node, "owner", area)
	undo.add_do_reference(node)
	undo.add_undo_method(parent, "remove_child", node)
	undo.commit_action()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)


## Adds a new item or magic to the shared kinds' scene, a copy of one there, with undo
func add_kind(area: Area, like: Record) -> Record:
	var record := like.duplicate() as Record
	undo.create_action("New %s" % ("Item" if like.list == NewKinds.ITEMS else "Magic"), UndoRedo.MERGE_DISABLE, area)
	undo.add_do_method(area.folder(like.list), "add_child", record, true)
	undo.add_do_property(record, "owner", area)
	undo.add_do_reference(record)
	undo.add_undo_method(area.folder(like.list), "remove_child", record)
	undo.commit_action()
	record.name = record.key
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(record)
	say("%s is new. Its name, %s and what it does are in the Inspector." % [record.title(),
			"model, picture" if like.list == NewKinds.ITEMS else "cost, damage, colour"])
	return record


func _selected_kind(area: Area, list: String) -> Record:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is Record and node.list == list:
			return node
	return area.records().filter(func(record: Record) -> bool: return record.list == list)[0]


## Adds a creature of a kind another area has, which becomes a new kind of the mod's. Null, and said why, when it cannot be.
func add_creature_from(area: Area, from: int, type: int, at: Vector3) -> Record:
	var before := SharedKinds.new_creatures().size()
	var key := AreaChanges.add_creature_kind(from, type)
	if key == "":
		say("%s cannot be written." % ModFiles.area_file(ModFiles.SHARED))
		return null
	if SharedKinds.new_creatures().size() > before:
		say("%s is a new kind of creature. Change what it is like in %s (open it again if it is open now); any area can have it." % [
				key, SHARED_LINE])
	var like: int = (area.area_data().first_with("creatures", "type").values() + [Record.ADDED])[0]
	var record := add_record(area, {"list": "creatures", "of": like, "values": {"type": key}}, at)
	record.name = "New %s" % area.creature_title(key)
	return record


func _choose_creature() -> void:
	var area := current_area()
	var dialog := ConfirmationDialog.new()
	dialog.title = "Add Creature From Area"
	dialog.ok_button_text = "Add"
	var areas := OptionButton.new()
	var kinds := OptionButton.new()
	for other: Dictionary in _all_areas:
		if int(other.area) != area.number:
			areas.add_item("%02d  %s" % [other.area, String(other.title).capitalize()], int(other.area))
	var list := func(_item: int) -> void:
		var problems := PackedStringArray()
		kinds.clear()
		if not Game.export_area(areas.get_selected_id(), problems):
			say(problems[0])
			return
		var data := AreaData.of(areas.get_selected_id())
		for type in data.count("creature_types"):
			if data.model("creature_%d" % type) != null:
				kinds.add_item(data.creature_type_name(type), type)
	areas.item_selected.connect(list)
	list.call(0)
	var box := VBoxContainer.new()
	box.add_child(areas)
	box.add_child(kinds)
	dialog.add_child(box)
	dialog.confirmed.connect(func() -> void:
		if kinds.selected >= 0:
			add_creature_from(area, areas.get_selected_id(), kinds.get_selected_id(), _ahead(area)))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free.call_deferred())
	add_child(dialog)
	dialog.popup_centered(Vector2i(360, 0))


# Where the view's middle meets the area, or some way ahead
func _ahead(area: Area) -> Vector3:
	var camera := EditorInterface.get_editor_viewport_3d().get_camera_3d().global_transform
	var direction := -camera.basis.z.normalized()
	var distance := area.distance_along(camera.origin, direction)
	return camera.origin + direction * (distance if distance < REACH else 3.0)


# ---- Playing ---------------------------------------------------------------------------------------------------------

## Saves the area and starts the game where the view is, on the floor under it
func play_here(more: PackedStringArray = []) -> void:
	var area := current_area()
	if area == null or area.number == AreaData.SHARED:
		say("Open an area to play in.")
		return
	if Game.missing() != "":
		say(Game.missing())
		return
	if _invincible.button_pressed:
		more = more + PackedStringArray(["--invincible"])
	EditorInterface.save_scene()
	save_story()
	save_title()
	var floor_there := _under_view(area)
	if floor_there == Vector3.INF:
		say("There is no floor under the view: move it over one to play there.")
		return
	var where: Variant = "%s/%s" % [ModFiles.folder().get_file(), area.key] if area.key != "" else area.number
	if game.play(where, Space.position_to_game(floor_there + Vector3.UP * Space.EYES), _heading_of_view(), ModFiles.MODS, more):
		say("Starting Zeptar in %s." % area.name)
	else:
		say("%s did not start." % Game.path(Game.PROGRAM))


## A new game begins under the view, looking its way: the mod's new_game.json says so
func begin_here() -> void:
	var area := current_area()
	if area == null or area.number == AreaData.SHARED:
		say("Open the area the game is to begin in.")
		return
	var floor_there := _under_view(area)
	if floor_there == Vector3.INF:
		say("There is no floor under the view: move it over one to begin there.")
		return
	var file := ModFiles.folder().path_join("new_game.json")
	var beginning := AreaChanges.read(file)
	beginning.merge({"format": 1, "area": area.id(), "position": Space.position_to_game(floor_there), "heading": _heading_of_view()}, true)
	if AreaChanges.write(file, beginning) and (ModFiles.exists() or ModFiles.set_details({})):
		say("A new game begins here, in %s. What the player has then can be written in %s." % [area.name, file])
	else:
		say("%s cannot be written." % file)


# The floor under the editor's view; INF: there is none
func _under_view(area: Area) -> Vector3:
	var from := EditorInterface.get_editor_viewport_3d().get_camera_3d().global_position
	var down := area.distance_along(from, Vector3.DOWN)
	return from + Vector3.DOWN * down if down != INF else Vector3.INF


func _heading_of_view() -> int:
	return Space.heading_to_game(EditorInterface.get_editor_viewport_3d().get_camera_3d().global_basis)


## Shows the mod's title in the Inspector
func edit_title() -> void:
	EditorInterface.inspect_object(title.title())
	say("The title is in the Inspector. It is saved as you change it.")


func save_title() -> void:
	for line in title.save():
		say("Title: %s" % line)


## Shows the mod's story in the Inspector
func edit_story() -> void:
	EditorInterface.inspect_object(story.story())
	say("The story is in the Inspector. It is saved as you change it.")


func save_story() -> void:
	for line in story.save():
		say("Story: %s" % line)


## Opens the script of what is selected, made first when it has none
func edit_behaviour() -> void:
	var area := current_area()
	var selected := EditorInterface.get_selection().get_selected_nodes().filter(func(node: Node) -> bool:
			return node is Record and Record.BEHAVIOURS.has(node.list))
	if area == null or selected.size() != 1:
		say("Select one creature, object, creature type or item to give a script.")
		return
	var record: Record = selected[0]
	if record.behaviour == "" or not FileAccess.file_exists(record.behaviour):
		var path := BehaviourFiles.make_for(record, area)
		if path != "":
			undo.create_action("Give a Script", UndoRedo.MERGE_DISABLE, area)
			undo.add_do_property(record, "behaviour", path)
			undo.add_undo_property(record, "behaviour", record.behaviour)
			undo.commit_action()
			EditorInterface.save_scene()
		_open_script(path)
	else:
		_open_script(record.behaviour)


func edit_mod_script() -> void:
	_open_script(BehaviourFiles.make_main())


func _open_script(path: String) -> void:
	if path == "":
		say("The script cannot be written in %s." % ModFiles.folder())
		return
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.edit_script(load(path))
	EditorInterface.set_main_screen_editor("Script")
	say("A mod with scripts runs code, so players turn it on themselves. Play Here turns it on for you.")


func _game_stopped() -> void:
	if not game.is_running(): # (not the one before, closed for a new start)
		say("Zeptar was closed.")


# ---- The mod ---------------------------------------------------------------------------------------------------------

func _mod_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Mod"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tab := VBoxContainer.new()
	tab.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(tab)
	var boxes := {}
	var now := ModFiles.details()
	for detail in ModFiles.DETAILS:
		tab.add_child(_label(detail.capitalize()))
		boxes[detail] = LineEdit.new()
		boxes[detail].text = str(now[detail])
		tab.add_child(boxes[detail])
	options.show_details(now)
	scroll.visibility_changed.connect(func() -> void: # (mod.json may have been changed by hand)
		if scroll.is_visible_in_tree() and not options.changed:
			options.show_details(ModFiles.details()))
	var save := func() -> bool:
		var typed := options.made() if options.changed else {}
		for detail: String in boxes:
			typed[detail] = boxes[detail].text
		var saved := ModFiles.set_details(typed)
		for problem in options.problems():
			say("%s: Zeptar leaves it out." % problem)
		options.changed = options.changed and not saved
		say("Saved." if saved else "%s/mod.json cannot be written." % ModFiles.folder())
		return saved
	tab.add_child(_button("Save Details", save))
	var script := _button("Mod's Script", edit_mod_script)
	script.tooltip_text = "Opens the script that runs for the whole mod, made first when there is none"
	tab.add_child(script)
	var tell := _button("Story", edit_story)
	tell.tooltip_text = "What happens in the mod: talks, events and shops, without a script"
	tab.add_child(tell)
	var look := _button("Title", edit_title)
	look.tooltip_text = "The picture and music of the title, and which of the game's logos, opening and ending are left out"
	tab.add_child(look)
	var make := _button("Make Mod...", func() -> void:
		if save.call():
			_choose_file(EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.stmod ; Zeptar mod"], make_package))
	make.tooltip_text = "Writes the mod as one file to share"
	tab.add_child(make)
	tab.add_child(options)
	return scroll


## Saves what is open and writes the mod as one file
func make_package(to: String) -> void:
	if current_area() != null:
		EditorInterface.save_scene()
	save_story()
	save_title()
	_make_models()
	var made := MadeModels.files()
	for file in ModFiles.whole_members():
		if made.has(file):
			continue
		say("%s may hold the game's own data: share its changes alone, as a .delta." % file)
	var problem := ModFiles.make_package(to)
	say(problem if problem != "" else "Made %s. Drop it on Zeptar's window to install it." % to)


# ---- Setup -----------------------------------------------------------------------------------------------------------

func _setup_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "Setup"
	_add_path(tab, "Zeptar Program", Game.PROGRAM, [])
	_add_path(tab, "Shadow Tower Disc Image", Game.DISC, ["*.cue, *.bin, *.iso ; Disc images"])
	return tab


func _add_path(tab: Control, text: String, setting: String, filters: Array) -> void:
	tab.add_child(_label(text))
	var row := HBoxContainer.new()
	var box := LineEdit.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.text = Game.path(setting)
	var change := func(to: String) -> void:
		box.text = to
		Game.choose_path(setting, to)
		Game.forget_exports()
		list_areas()
	box.text_submitted.connect(change)
	row.add_child(box)
	row.add_child(_button("Browse...", func() -> void:
		_choose_file(EditorFileDialog.FILE_MODE_OPEN_FILE, filters, change)))
	tab.add_child(row)


# ---- Small parts -----------------------------------------------------------------------------------------------------

func _choose_file(mode: EditorFileDialog.FileMode, filters: Array, chosen: Callable) -> void:
	var dialog := EditorFileDialog.new()
	dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.filters = PackedStringArray(filters)
	dialog.file_selected.connect(chosen)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free.call_deferred())
	add_child(dialog)
	dialog.popup_file_dialog()


static func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


static func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(pressed)
	return button
