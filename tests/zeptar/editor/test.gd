## Run in the editor by tools/zeptar_editor_test.py, in a copy of the project: opens areas, checks an unchanged one saves
## nothing, changes one as a person would, saves, opens it again, compares, and plays it in Zeptar.
@tool
extends EditorPlugin

const Area := preload("res://addons/verdot/zeptar/area.gd")
const AreaChanges := preload("res://addons/verdot/zeptar/area_changes.gd")
const Dock := preload("res://addons/verdot/zeptar/dock.gd")
const Figure := preload("make_figure.gd")
const MadeMap := preload("make_map.gd")
const Game := preload("res://addons/verdot/zeptar/game.gd")
const MapFaces := preload("res://addons/verdot/zeptar/map_making/map_faces.gd")
const MapFile := preload("res://addons/verdot/zeptar/map_making/map_file.gd")
const ModelFile := preload("res://addons/verdot/zeptar/models/model_file.gd")
const ModFiles := preload("res://addons/verdot/zeptar/mod_files.gd")
const Record := preload("res://addons/verdot/zeptar/record.gd")
const SharedKinds := preload("res://addons/verdot/zeptar/shared_kinds.gd")
const Space := preload("res://addons/verdot/zeptar/space.gd")
const PLAY_S := 40.0
const MAP := "res://models/hall.glb"
const FIGURE := "res://models/figure.glb"

var _failed := 0
var _checked := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _frames(20)
	Game.choose_path(Game.PROGRAM, OS.get_environment("TEST_ZEPTAR"))
	Game.choose_path(Game.DISC, OS.get_environment("TEST_DISC"))
	var dock: Dock = EditorInterface.get_base_control().find_children("Verdot", "VBoxContainer", true, false)[0]
	_space()
	_models()
	dock.list_areas()
	_check("the areas are listed", dock._all_areas.size() == 36)
	for number in OS.get_environment("TEST_AREAS").split(","):
		await _unchanged(dock, int(number))
	await _changed(dock)
	await _shared(dock)
	await _new_items(dock)
	await _new_magic(dock)
	await _borrowed(dock)
	await _scripts(dock)
	_options(dock)
	await _play(dock)
	await _own_area(dock)
	await _reshaped(dock)
	await _pasted_together(dock)
	await _package(dock)
	print("%d of %d failed" % [_failed, _checked])
	get_tree().quit(1 if _failed > 0 else 0)


func _space() -> void:
	var ok := true
	for turns: Array in [[0, 256, 0], [1000, 700, 3000], [4000, 900, 1], [10, 3500, 2048]]:
		var back := Space.rotation_to_godot(Space.rotation_to_game(Space.rotation_to_godot(turns)))
		ok = ok and back.is_equal_approx(Space.rotation_to_godot(turns))
	for facing in range(0, 4096, 37):
		ok = ok and Space.facing_to_game(Basis.from_euler(Space.facing_to_godot(facing))) == facing
	_check("turns go to Godot's space and back", ok)


# A glTF file with a skeleton, two animations and a see-through part, as a creature and as an item of the game's
func _models() -> void:
	DirAccess.make_dir_recursive_absolute("res://models")
	_check("a glTF file is made", Figure.write(FIGURE) == OK)
	var creature := ModelFile.new(FIGURE, ModelFile.CREATURE)
	_check("  a creature of it", creature.problem == "" and creature.model.decode_u32(0) + 4 == creature.model.size())
	const CLIPS_AT := 20
	var clip := func(number: int) -> int: return creature.model.decode_u32(CLIPS_AT + number * 4)
	var hop: int = clip.call(0) # (the one with no number)
	_check("  with its animations at their numbers", creature.model.decode_u32(hop) == 5 and creature.model.decode_u32(clip.call(1)) == 10
			and clip.call(2) == hop)
	var lengths := 0
	var highest := 0
	var frames := creature.model.decode_u32(12)
	for key in 5:
		var at := creature.model.decode_u32(hop + 4 + key * 4)
		lengths += creature.model.decode_u16(at)
		highest = mini(highest, creature.model.decode_s16(creature.model.decode_u32(frames + creature.model.decode_u8(at + 2) * 4) + 2))
	_check("  which hops as high as the file's", lengths == 4096 and highest in range(-500, -390))
	var item := ModelFile.new(FIGURE, ModelFile.ITEM)
	_check("  its faces look outwards, as the disc's do", _volume(item.model) < 0)
	_check("  an item of it", item.problem == "" and item.model.decode_u32(8) == 12 and item.model.decode_u32(4) == 0)
	_check("  what is no glTF file says so", ModelFile.new("res://project.godot", ModelFile.ITEM).problem != "")


func _unchanged(dock: Dock, number: int) -> void:
	dock.open_area(number)
	await _frames(5)
	var area := dock.current_area()
	_check("area %d is opened" % number, area != null and area.number == number and dock._area_part.visible)
	if area == null:
		return
	var data := area.area_data()
	var blocks := area.records().filter(func(record: Record) -> bool: return record.list == "blocks")
	var creatures := area.records().filter(func(record: Record) -> bool: return record.list == "creatures")
	_check("  its blocks and creatures are drawn", blocks.any(func(r: Record) -> bool: return r._visual is MeshInstance3D and r._walked != null)
			and creatures.all(func(r: Record) -> bool: return r._visual is MeshInstance3D))
	# what does not fly has a floor just under itself, so the blocks are where and turned as the game has them (aside: many
	# stand on the line between two blocks, which a ray can slip through)
	const ASIDE := Vector3(0.011, 0.5, 0.017)
	var on_floor := creatures.filter(func(r: Record) -> bool: return absf(area.distance_along(r.position + ASIDE, Vector3.DOWN) - ASIDE.y) < 0.05)
	_check("  the creatures stand on them (%d of %d)" % [on_floor.size(), creatures.size()], on_floor.size() * 2 >= creatures.size())
	EditorInterface.save_scene()
	await _frames(2)
	_check("  saved unchanged, the mod has nothing of it", not FileAccess.file_exists(ModFiles.area_file(number)))


func _changed(dock: Dock) -> void:
	dock.open_area(17)
	await _frames(5)
	var area := dock.current_area()
	var maid := _find(area, "creatures", 48)
	_check("its Inspector has the fields but where it stands", _shows(maid, "drop_items") and _shows(maid, "type") and not _shows(maid, "offset"))
	maid.position += Vector3(0, 0, -1.6)
	maid.rotation.y = -PI / 2
	maid.set("drop_items", [266, 65535, 65535])
	maid.set("spawn_cost", 11)
	maid.set("spawn_cost", int(maid.disc_values().spawn_cost)) # (as it was: not a change)
	area.events_off = 1 << Area.EVENTS.find("arrival") | 1 << Area.EVENTS.find("creatures")
	var kind := _find(area, "creature_types", int(maid.all_values().type))
	kind.set("max_hp", 777)
	_find(area, "items", _first(area, "items")).free()
	var twin := maid.duplicate() as Record
	maid.get_parent().add_child(twin, true)
	twin.owner = area
	twin.position += Vector3(1, 0, 0)
	_check("a duplicate is a new one", twin.index == Record.ADDED and twin.copy_of == 48)
	var sword := dock.add_record(area, _choice(dock, "Item: SHORT SWORD (0)"), maid.position + Vector3(0, 0, 1))
	await _frames(3)
	_check("an item is added", sword.get_parent().name == "Items" and sword.all_values().item == 0)
	EditorInterface.save_scene()
	await _frames(2)
	var json := AreaChanges.read(ModFiles.area_file(17))
	var changed: Dictionary = json.get("changed", {}).get("creatures", {}).get("48", {})
	_check("the changes are in the mod", changed == {"position": [312320.0, 262144.0, 257600.0], "facing": 1024.0, "drop_items": [266.0, 65535.0, 65535.0]}
			and json.changed.creature_types == {str(kind.index): {"max_hp": 777.0}})
	_check("  the events switched off", json.get("events_off") == ["arrival", "creatures"])
	_check("  the one taken away", json.get("removed", {}).get("items", []).size() == 1 and json.removed.size() == 1)
	_check("  and the new ones", json.added.creatures.size() == 1 and json.added.creatures[0].copy_of == 48.0
			and json.added.items.size() == 1 and json.added.items[0].item == 0.0)
	_check("  with a mod.json for Zeptar", ModFiles.details().get("game") == "zeptar")
	EditorInterface.reload_scene_from_path(area.scene_file_path)
	await _frames(5)
	EditorInterface.save_scene()
	await _frames(2)
	_check("opened and saved again, the same", AreaChanges.read(ModFiles.area_file(17)) == json)
	# made again from the mod alone, as in a fresh copy of the project
	var again := AreaChanges.scene_of(17, json)
	_check("made again from the mod, the same", AreaChanges._whole(AreaChanges.of_scene(again, PackedStringArray())) == AreaChanges._whole(json))
	again.free()


func _shared(dock: Dock) -> void:
	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	var shared := dock.current_area()
	var sword := _find(shared, "item_types", 0)
	_check("the kinds of item and object are opened", shared != null and sword != null and sword.name == "SHORT SWORD 0"
			and _find(shared, "object_types", 38) != null and not dock._area_part.visible)
	sword.set("weight", 5)
	var blank := _find(shared, "item_types", 70)
	blank.set("starts_from", 3)
	blank.set("item_name", "Moon Blade")
	blank.set("price", 9)
	_check("  a new item starts as another", blank.get("weight") == _find(shared, "item_types", 3).get("weight") and blank.title() == "Moon Blade")
	blank.set("drawn_with", FIGURE)
	AreaChanges.write(ModFiles.folder() + "/shared.json", {"format": 1, "names": {"creatures": {"140": "Marsh Imp"}}})
	EditorInterface.save_scene()
	await _frames(2)
	_check("  and saved in shared.json", AreaChanges.read(ModFiles.folder() + "/shared.json")
			== {"format": 1.0, "changed": {"item_types": {"0": {"weight": 5.0}, "70": {"copy_of": 3.0, "price": 9.0,
			"model": float(blank.get("model")), "model_file": FIGURE}}},
			"names": {"items": {"70": "Moon Blade"}, "creatures": {"140": "Marsh Imp"}}})
	var again := AreaChanges.scene_of(Dock.AreaData.SHARED, AreaChanges.read(ModFiles.folder() + "/shared.json"))
	_check("  and made again from the mod", _find(again, "item_types", 70).texts == {"items": "Moon Blade"} and _find(again, "item_types", 70).copy_of == 3)
	again.free()
	var model := ModFiles.folder() + "/files/COM/ITEM.T/%04d.bin" % (int(blank.get("model")) * 2)
	_check("  with a model of its own", FileAccess.file_exists(model) and blank.get("model") != _find(shared, "item_types", 3).get("model"))
	sword.set("drawn_with", FIGURE)
	EditorInterface.save_scene()
	var second := ModFiles.folder() + "/files/COM/ITEM.T/%04d.bin" % (int(sword.get("model")) * 2)
	_check("  two items have two", second != model and FileAccess.file_exists(second))
	var picture := Image.create_empty(300, 100, false, Image.FORMAT_RGBA8)
	picture.fill_rect(Rect2i(50, 20, 200, 50), Color.RED)
	picture.save_png("res://models/icon.png")
	sword.set("menu_picture", "res://models/icon.png")
	EditorInterface.save_scene()
	var icon := int(sword.get("icon"))
	var icons := [0, 200, 400, 600].map(func(size: int) -> PackedByteArray:
			return FileAccess.get_file_as_bytes(ModFiles.folder() + "/files/COM/ICON.T/%04d.bin" % (icon + size)))
	_check("  an icon in the four sizes, under a free number", icon == 79 and icons.map(func(bytes: PackedByteArray) -> Vector2i:
			return Vector2i(bytes.decode_u16(16), bytes.decode_u16(18))) == [Vector2i(56, 28), Vector2i(292, 124), Vector2i(24, 24), Vector2i(128, 128)])
	_check("  the picture in the middle, the rest see-through", icons[0].decode_u16(20) == 0
			and icons[0].decode_u16(20 + (14 * 56 + 28) * 2) == 31 and icons[0].decode_u16(20 + (2 * 56 + 28) * 2) == 0
			and icons[3].decode_u16(20 + (20 * 128 + 64) * 2) == 0)
	sword.set("menu_picture", "")
	EditorInterface.save_scene()
	_check("  and none when it is taken away", int(sword.get("icon")) == int(sword.disc_values().icon)
			and not FileAccess.file_exists(ModFiles.folder() + "/files/COM/ICON.T/0679.bin"))
	sword.set("menu_picture", "res://models/icon.png")
	sword.set("held_with", FIGURE)
	EditorInterface.save_scene()
	_check("  one for the hand is made beside the disc's files", FileAccess.file_exists(ModFiles.folder() + "/held/0000.bin")
			and FileAccess.file_exists(ModFiles.folder() + "/held/0000.tim"))
	sword.set("held_with", "")
	EditorInterface.save_scene()
	_check("  and taken away", not FileAccess.file_exists(ModFiles.folder() + "/held/0000.bin")
			and not FileAccess.file_exists(ModFiles.folder() + "/held/0000.tim"))
	var needles := _find(shared, "magic", 3)
	var ring := _find(shared, "item_types", 196)
	_check("  magic has its name, cost and damage", needles.title() == "FROZEN HORNET" and needles.get("mp_cost") == 39
			and needles.get("element_damage")[1] == 9 and _find(shared, "magic", 60).get("script_file") == null)
	var given: int = ring.get("gives_magic")
	needles.set("mp_cost", 12)
	needles.set("magic_name", "Ice Needles")
	ring.set("gives_magic", given)
	_check("  a ring says which it gives", given != 0 and ring.spells == [-1])
	ring.set("gives_magic", 1 << 3 | 1 << 16)
	EditorInterface.save_scene()
	var with_magic := AreaChanges.read(ModFiles.folder() + "/shared.json")
	_check("  both are saved", with_magic.changed.get("magic") == {"3": {"mp_cost": 12.0}} and with_magic.names.get("magic") == {"3": "Ice Needles"}
			and with_magic.changed.item_types["196"] == {"spells": [3.0, 16.0]})
	var made_again := AreaChanges.scene_of(Dock.AreaData.SHARED, with_magic)
	_check("  and read again", _find(made_again, "magic", 3).texts == {"magic": "Ice Needles"} and _find(made_again, "item_types", 196).spells == [3, 16]
			and _find(made_again, "item_types", 3).texts.is_empty())
	made_again.free()
	var statue := _find(shared, "object_types", 230)
	statue.set("starts_from", 2)
	statue.set("drawn_with", FIGURE)
	EditorInterface.save_scene()
	_check("  an object has a model and a picture", FileAccess.file_exists(ModFiles.folder() + "/files/COM/MO.T/0690.bin")
			and FileAccess.file_exists(ModFiles.folder() + "/files/COM/MO.T/0692.bin"))
	statue.set("drawn_with", "")
	statue.set("starts_from", -1)
	sword.set("drawn_with", "")
	EditorInterface.save_scene()
	_check("  and one no longer wanted is taken away", not FileAccess.file_exists(second) and FileAccess.file_exists(model))


# Items the mod adds, by name: from the dock and as a copy of a node, their files, and in an area
func _new_items(dock: Dock) -> void:
	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	var shared := dock.current_area()
	_check("a new item is offered with the kinds of item", dock._new_item.visible)
	var hammer := dock.add_kind(shared, _find(shared, "item_types", 3))
	_check("  it begins as the one selected, under a name of its own", hammer.key != "" and hammer.index == -1 and hammer.copy_of == 3
			and hammer.get("weight") == _find(shared, "item_types", 3).get("weight") and hammer.get_parent().name == "Items")
	hammer.set("name_in_files", "Not This")
	_check("  a name the game refuses is not taken", hammer.key != "Not This")
	hammer.set("name_in_files", "war_hammer")
	hammer.set("item_name", "War Hammer")
	hammer.set("item_description", "Heavy.")
	hammer.set("price", 9)
	hammer.set("drawn_with", FIGURE)
	hammer.set("held_with", FIGURE)
	hammer.set("menu_picture", "res://models/icon.png")
	var copy := hammer.duplicate() as Record
	hammer.get_parent().add_child(copy)
	copy.owner = shared
	_check("  a copy of its node is another", copy.key == "war_hammer_2" and copy.copy_of == 3 and copy.get("price") == 9)
	EditorInterface.save_scene()
	await _frames(2)
	var file := ModFiles.folder() + "/shared.json"
	var json := AreaChanges.read(file)
	var saved := {"copy_of": 3.0, "name": "War Hammer", "description": "Heavy.", "price": 9.0, "model_file": FIGURE, "held_file": FIGURE,
			"icon_file": "res://models/icon.png"}
	_check("  both are saved whole", json.get("new") == {"item_types": {"war_hammer": saved, "war_hammer_2": saved}})
	var folder := ModFiles.folder() + "/items/war_hammer/"
	_check("  their files are in folders of their own", ["model.bin", "model.tim", "held.bin", "held.tim", "icon.tim", "icon_wide.tim",
			"icon_small.tim", "icon_large.tim"].all(func(one: String) -> bool: return FileAccess.file_exists(folder + one)))
	copy.free()
	EditorInterface.save_scene()
	_check("  and go with it", not DirAccess.dir_exists_absolute(ModFiles.folder() + "/items/war_hammer_2") and FileAccess.file_exists(folder + "model.bin"))
	json = AreaChanges.read(file)
	json.new.item_types["light_hammer"] = {"copy_of": "war_hammer", "weight": 1.0}
	json.new.item_types["theirs"] = {"copy_of": "other-mod/thing"}
	var again := AreaChanges.scene_of(Dock.AreaData.SHARED, json)
	var light := again.records().filter(func(record: Record) -> bool: return record.key == "light_hammer")[0] as Record
	_check("  one that is a copy of it is read with all it has", light.copy_of == 3 and light.values == {"price": 9.0, "weight": 1.0} and light.texts.get("items") == "War Hammer")
	_check("  one of another mod's is kept as it is", AreaChanges.with_the_rest(AreaChanges.of_scene(again, PackedStringArray()), json, again.kinds_known).new.item_types.get("theirs")
			== {"copy_of": "other-mod/thing"})
	again.free()

	dock.open_area(17)
	await _frames(5)
	var area := dock.current_area()
	var choice: Dictionary = _choice(dock, "Item: War Hammer")
	var lying := dock.add_record(area, choice, Space.position_to_godot([309320, 262144, 257600]))
	await _frames(2)
	_check("  it can be put in an area, drawn as it is", lying.values.item == "war_hammer" and lying.title() == "War Hammer" and lying._visual.mesh.get_aabb().size.y > 2.4)
	var maid := area.records().filter(func(record: Record) -> bool: return record.list == "creatures")[0] as Record
	var drops: Array = maid.get("drop_items")
	drops[0] = lying.get("item") # (the Inspector's number for it)
	maid.set("drop_items", drops)
	_check("  and be dropped", maid.values.drop_items[0] == "war_hammer" and maid.get("drop_items") == drops)
	EditorInterface.save_scene()
	var map := AreaChanges.read(ModFiles.area_file(17))
	_check("  both by name in the mod", map.added.items.any(func(item: Dictionary) -> bool: return item.item is String and item.item == "war_hammer")
			and map.changed.creatures.values().any(func(one: Dictionary) -> bool: return one.has("drop_items") and one.drop_items[0] is String))
	maid.set("drop_items", maid.disc_values().drop_items)
	lying.free()
	EditorInterface.save_scene()


# Magic of the mod's own, and a ring that gives it beside the disc's
func _new_magic(dock: Dock) -> void:
	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	var shared := dock.current_area()
	_check("new magic is offered with the kinds of item", dock._new_magic.visible)
	var frost := dock.add_kind(shared, _find(shared, "magic", 3))
	_check("  it begins as the one selected", frost.key != "" and frost.copy_of == 3 and frost.get_parent().name == "Magic"
			and frost.get("mp_cost") == _find(shared, "magic", 3).get("mp_cost") and _shows(frost, "starts_from") and _shows(frost, "script_file") and not _shows(frost, "colour"))
	frost.set("name_in_files", "frost")
	frost.set("magic_name", "Frost")
	frost.set("magic_description", "Cold.")
	frost.set("mp_cost", 5)
	frost.set("one_colour", true)
	_check("  its colour is asked for when it has one", _shows(frost, "colour") and frost.get("colour") == Color.WHITE)
	frost.set("colour", Color8(0x40, 0xC0, 0xFF))
	frost.set("drawn_with", FIGURE)
	frost.set("with_glow", false)
	_check("  only the mod's own can be drawn with another model", _shows(frost, "drawn_with") and not _shows(_find(shared, "magic", 3), "drawn_with"))
	var unused := dock.add_kind(shared, _find(shared, "magic", 2))
	_check("  one that starts from magic with no name starts from the first", unused.copy_of == 0)
	unused.set("name_in_files", "spark")
	var ring := _find(shared, "item_types", 197)
	var bits: int = ring.get("gives_magic")
	ring.set("gives_new_magic", [0])
	ring.set("gives_new_magic", ring.get("gives_new_magic") + [0])
	_check("  a ring gives both, beside the disc's", ring.spells.slice(-2) == ["frost", "spark"] and ring.get("gives_magic") == bits)
	ring.set("gives_magic", 1 << 3)
	_check("  which can change without them", ring.spells == [3, "frost", "spark"])
	EditorInterface.save_scene()
	await _frames(2)
	var json := AreaChanges.read(ModFiles.folder() + "/shared.json")
	_check("  all is saved", json.new.get("magic") == {"frost": {"copy_of": 3.0, "name": "Frost", "description": "Cold.", "mp_cost": 5.0, "tint": "#40c0ff",
			"model_file": FIGURE, "glow": false},
			"spark": {"copy_of": 0.0}} and json.changed.item_types.get("197") == {"spells": [3.0, "frost", "spark"]})
	_check("  its model is made for the game", ["shot.bin", "shot.tim"].all(func(file: String) -> bool:
			return FileAccess.file_exists("%s/magic/frost/%s" % [ModFiles.folder(), file])))
	json.new.magic["rime"] = {"copy_of": "frost", "mp_cost": 1.0}
	var again := AreaChanges.scene_of(Dock.AreaData.SHARED, json)
	var rime := again.records().filter(func(record: Record) -> bool: return record.key == "rime")[0] as Record
	_check("  and read again", rime.copy_of == 3 and rime.values == {"mp_cost": 1.0} and rime.tint == "#40c0ff" and rime.model_file == FIGURE and not rime.glows
			and rime.texts == {"magic": "Frost", "magic_descriptions": "Cold."} and _find(again, "item_types", 197).spells == [3, "frost", "spark"])
	again.free()
	ring.set("gives_new_magic", [])
	ring.set("gives_magic", bits)
	_check("  a ring as it was says nothing", ring.spells == [-1])
	frost.free()
	unused.free()
	EditorInterface.save_scene()


# A kind of creature of area 1's in area 17
func _borrowed(dock: Dock) -> void:
	dock.open_area(17)
	await _frames(5)
	Game.export_area(1, PackedStringArray())
	var area := dock.current_area()
	var guardian := dock.add_creature_from(area, 1, 10, Space.position_to_godot([309320, 262144, 257600]))
	await _frames(3)
	_check("a creature of another area's is added", guardian._visual is MeshInstance3D and guardian.title() == "GUARDIAN"
			and guardian.all_values().type == "guardian")
	var second := dock.add_creature_from(area, 1, 10, guardian.position)
	_check("  another of its kind is of the same, with an id of its own", second.all_values().type == "guardian" and second.id != guardian.id
			and SharedKinds.new_creatures().keys() == ["guardian"])
	var third := guardian.duplicate() as Record
	guardian.get_parent().add_child(third)
	third.owner = area
	_check("  so has a copy of its node", third.id != "" and third.id != guardian.id)
	third.free()
	guardian.set("name_in_files", "gate_guard")
	second.set("name_in_files", "gate_guard")
	_check("  it has a name for scripts, which no other can take", guardian.id == "gate_guard" and guardian.get("name_in_files") == "gate_guard"
			and second.id != "gate_guard")
	guardian.set("type", guardian.get("type"))
	_check("  the Inspector's number for its kind is its name", guardian.values.type == "guardian")
	var blade := area.records().filter(func(record: Record) -> bool: return record.list == "items")[0] as Record
	blade.set("item", 70)
	await _frames(2)
	_check("  the mod's item is drawn in an area", blade.title() == "Moon Blade" and blade._visual.mesh.get_aabb().size.y > 2.4)
	blade.set("item", blade.disc_values().item)
	EditorInterface.save_scene()
	await _frames(2)
	var placed: Array = AreaChanges.read(ModFiles.area_file(17)).added.creatures
	_check("  both are in the mod by name", placed.size() >= 2 and placed.filter(func(one: Dictionary) -> bool:
			return one.get("type") is String and one.type == "guardian" and one.has("id")).size() == 2)

	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	EditorInterface.save_scene() # (it may have been open since before there was the kind)
	_check("  saving the shared kinds keeps it", SharedKinds.new_creatures().has("guardian"))
	EditorInterface.close_scene()
	await _frames(3)
	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	var kind := dock.current_area().records().filter(func(record: Record) -> bool: return record.key == "guardian")[0] as Record
	_check("  it is shown with the shared kinds, as its area has it", kind.get("max_hp") == 480 and kind.get_parent().name == "Creatures")
	kind.set("max_hp", 90)
	kind.set("creature_name", "Stone Guard")
	kind.set("drawn_with", FIGURE)
	_check("  it can have a page in the creature book", kind.get("in_creature_book") == false and not _has_setting(kind, "book_text"))
	kind.set("in_creature_book", true)
	kind.set("book_text", "IT DOES NOT SLEEP.")
	kind.set("book_type", "undead")
	kind.set("book_soul_points", 7)
	kind.set("book_hp", 5)
	kind.set("book_hp", -1)
	kind.set("book_abilities", 0b11111)
	_check("  as the Inspector shows it", _has_setting(kind, "book_text") and kind.get("book_soul_points") == 7 and kind.get("book_hp") == -1
			and kind.get("book_abilities") == 0b111 and kind.get("book_type") == "undead")
	EditorInterface.save_scene()
	await _frames(2)
	_check("  and changed there", AreaChanges.read(ModFiles.area_file(Dock.AreaData.SHARED)).new.creature_types
			== {"guardian": {"copy_of": 10.0, "from_area": 1.0, "max_hp": 90.0, "name": "Stone Guard", "model_file": FIGURE,
			"book": {"text": "IT DOES NOT SLEEP.", "type": "undead", "soul_points": 7.0, "abilities": ["laugh", "scream", "hurl rock"]}}})
	_check("  with its model", ["model.bin", "model.tim"].all(func(one: String) -> bool:
			return FileAccess.file_exists(ModFiles.folder() + "/creatures/guardian/" + one)))
	EditorInterface.close_scene()
	await _frames(3)
	dock.open_area(Dock.AreaData.SHARED)
	await _frames(5)
	var read_again := dock.current_area().records().filter(func(record: Record) -> bool: return record.key == "guardian")[0] as Record
	_check("  the page is read again", read_again.get("in_creature_book") and read_again.get("book_text") == "IT DOES NOT SLEEP.")
	dock.open_area(17)
	await _frames(5)
	var again := dock.current_area().records().filter(func(record: Record) -> bool: return record.all_values().get("type") is String)[0] as Record
	again.refresh()
	_check("  it has the name it was given", again.title() == "Stone Guard")
	_check("  it is drawn as the mod's model", again._visual is MeshInstance3D and again._visual.mesh.get_aabb().size.y > 2.4)
	EditorInterface.save_scene()
	await _frames(2)
	_check("  opened and saved again, the same", AreaChanges.read(ModFiles.area_file(17)).added.creatures == placed)


# A script for a creature, made and written by the test, and one for the mod
func _scripts(dock: Dock) -> void:
	dock.open_area(17)
	await _frames(5)
	EditorInterface.get_selection().clear()
	var oblid := _find(dock.current_area(), "creatures", 5) # (the maid comes only late in the story)
	oblid.position = Space.position_to_godot([311320, 262144, 257600])
	EditorInterface.get_selection().add_node(oblid)
	dock.edit_behaviour()
	dock.edit_mod_script()
	await _frames(5)
	var changed: Dictionary = AreaChanges.read(ModFiles.area_file(17)).changed.creatures["5"]
	_check("a creature is given a script", changed.get("behaviour") == "scripts/oblid.gd"
			and FileAccess.get_file_as_string(ModFiles.folder() + "/scripts/oblid.gd").begins_with("extends ZeptarCreatureBehavior"))
	_check("  and the mod one", ModFiles.details().get("script") == "scripts/main.gd")
	for path: String in ["scripts/oblid.gd", "scripts/main.gd"]:
		var script := load(ModFiles.folder().path_join(path)) as GDScript
		_check("  %s has no errors" % path, script != null and script.reload(true) == OK)
	FileAccess.open(ModFiles.folder() + "/scripts/oblid.gd", FileAccess.WRITE).store_string(
			"extends ZeptarCreatureBehavior\n\n\nfunc on_spawn() -> void:\n\tgame.log(\"%s came\" % creature.name)\n")


# Settings and keys made in the Mod tab, for the mod's script
func _options(dock: Dock) -> void:
	var options := dock.options
	ModFiles.set_details({"settings": [{"key": "size", "type": "choice", "choices": ["Small", "Large"], "default": 1, "note": "kept"}]})
	options.show_details(ModFiles.details())
	_check("a mod's settings are shown", options.made().settings == [{"key": "size", "type": "choice", "choices": ["Small", "Large"],
			"default": 1, "note": "kept", "label": "", "help": ""}] and not options.changed)
	for button: Button in options.find_children("*", "Button", false, false):
		button.pressed.emit()
	var speed: Node = options._settings.get_child(1)
	for named: Array in [["key", "speed"], ["label", "Speed"], ["min", "1"], ["max", "3"], ["default", "7"]]:
		speed.boxes[named[0]].text = named[1]
	speed.type.select(2)
	speed.type.item_selected.emit(2)
	_check("  a number's own lines are there, a choice's are not", speed.boxes.max.get_parent().visible
			and not speed.boxes.choices.get_parent().visible)
	var key: Node = options._keys.get_child(0)
	key.boxes.key.text = "size of it"
	_check("  a name Zeptar would leave out is said", options.problems().size() == 1 and options.problems()[0].contains("size of it"))
	key.boxes.key.text = "open"
	key.boxes.default.text = "B"
	_check("  and nothing else is", options.problems().is_empty() and options.changed)
	for button: Button in dock.find_children("*", "Button", true, false):
		if button.text == "Save Details":
			button.pressed.emit()
	var now := ModFiles.details()
	_check("  and all saved in mod.json", now.settings.size() == 2 and now.settings[1].default == 3 and now.settings[1].max == 3
			and now.settings[0].note == "kept" and now.keys == [{"key": "open", "label": "", "default": "B"}]
			and now.game == "zeptar" and now.script == "scripts/main.gd" and not options.changed)
	FileAccess.open(ModFiles.folder() + "/scripts/main.gd", FileAccess.WRITE).store_string(
			"extends ZeptarModBehavior\n\n\nfunc on_loaded() -> void:\n\tgame.log(\"speed %d, open %s\" % [setting(\"speed\"), key_bound(\"open\")])\n")


# Zeptar starts at the view with the mod, without a window, and says so
func _play(dock: Dock) -> void:
	var said := PackedStringArray()
	dock.game.told.connect(func(line: String) -> void: said.append(line), CONNECT_DEFERRED)
	var camera := EditorInterface.get_editor_viewport_3d().get_camera_3d()
	camera.global_transform = Transform3D(Basis.from_euler(Vector3(0, 1156 * TAU / 4096, 0)), Space.position_to_godot([316720, 259000, 256900]))
	var beginning := ModFiles.folder() + "/new_game.json"
	AreaChanges.write(beginning, {"format": 1, "items": {"266": 5}})
	dock.begin_here()
	_check("a new game begins under the view, with what the mod says of it", AreaChanges.read(beginning) == {"format": 1.0, "items": {"266": 5.0},
			"area": 17.0, "position": [316720.0, 262144.0, 256900.0], "heading": 1156.0})
	await _story(dock)
	await _title(dock)
	dock.play_here(["--headless", "--no-audio", "--max-vblanks", "600"])
	_check("the game starts", dock.game.is_running())
	var end := Time.get_ticks_msec() + PLAY_S * 1000
	while dock.game.is_running() and Time.get_ticks_msec() < end:
		await _frames(1)
	await _frames(3)
	_check("  where the view is, on the floor", "\n".join(said).contains("Teleported: area 17 at 316720 260544 256900"))
	_check("  with the mod, and nothing wrong in it", "\n".join(said).contains("[mods]") and not "\n".join(said).contains("left out") and not "\n".join(said).contains("cannot"))
	_check("  and its scripts", "\n".join(said).contains("[scripts] OBLID came"))
	_check("  which know the mod's settings and keys", "\n".join(said).contains("[scripts] speed 3, open B"))
	print("\n".join(said))
	dock.game.stop()


# A story made in the Inspector: what is written, and read again as it was
func _story(dock: Dock) -> void:
	var file := ModFiles.folder() + "/story.json"
	var by_hand := {"format": 1.0, "note": "mine", "events": [{"when": "area_entered", "area": 17.0, "once": true, "odd": 3.0,
			"if": [{"is": "has", "item": 284.0, "not": true}], "do": [{"do": "say", "text": "Hello"}, {"do": "warp", "area": "hall"},
				{"do": "warp", "area": 5.0, "position": [1000.0, 2000.0, -3000.0], "heading": 1024.0}, {"do": "shop", "shop": "smithy"}]}],
			"steps": {"both": [{"do": "stop"}]}, "shops": {"smithy": {"sells": [{"item": "moon_blade", "price": 3.0}]}},
			"music": [{"area": 17.0, "if": [{"is": "marked", "name": "calm"}], "file": "music/hall.ogg", "fade": 0.5}],
			"quests": {"rats": {"title": "Rats", "stages": [{"stage": "asked", "text": "Kill them."}, {"stage": "over", "text": "Done", "ends": true}]}},
			"people": [{"creature": "smith", "does": "walk", "path": [[1000.0, 2000.0, 3000.0], [0.0, 0.0, 5.0]]}, {"creature": 5.0, "fights": "when_hurt", "safe": true}]}
	AreaChanges.write_as_it_is(file, by_hand)
	dock.edit_story()
	var story: ZeptarStory = dock.story.story()
	_check("a story written by hand opens as it is: %s" % JSON.stringify(story.to_json()), JSON.parse_string(JSON.stringify(story.to_json())) == by_hand)
	_check("  an item with its name: %s" % story.events[0].get("if")[0].get("item"), String(story.events[0].get("if")[0].get("item")).begins_with("284 "))
	_check("  a place in metres", story.events[0].get("do")[2].get("position") == Vector3(1, -2, 3) and is_equal_approx(story.events[0].get("do")[2].get("heading"), 90.0))
	dock.save_story()
	_check("  and is not written again for that", AreaChanges.read(file) == by_hand)
	var event := ZeptarStoryEvent.new()
	event.set("when", "came_near")
	event.set("position", Vector3(4, 5, 6))
	var step := ZeptarStoryStep.new()
	_check("a step is one that speaks at first", step.get("do") == "say" and _has_field(step, "text") and not _has_field(step, "item"))
	step.set("do", "give")
	step.set("item", "moon_blade")
	_check("  another has other fields", _has_field(step, "item") and not _has_field(step, "text") and step.resource_name == "Give: moon_blade")
	event.set("do", [step, null])
	story.events.append(event)
	await get_tree().create_timer(Dock.STORY_SAVED_EVERY_S + 0.5).timeout
	_check("what is added in the Inspector is written by itself", AreaChanges.read(file).events[1] == {"when": "came_near", "position": [4000.0, -5000.0, -6000.0],
			"do": [{"do": "give", "item": "moon_blade"}]})
	DirAccess.remove_absolute(file)
	AreaChanges.write(file, {"format": 1, "events": [{"when": "game_begun", "do": [{"do": "notice", "text": "Played"}]}]})


# The mod's title made in the Inspector, with a picture that was not in the mod's folder
func _title(dock: Dock) -> void:
	var file := ModFiles.folder() + "/title.json"
	dock.edit_title()
	dock.save_title()
	_check("a title nothing was done to is not written", not FileAccess.file_exists(file))
	var picture := Image.create(64, 48, false, Image.FORMAT_RGB8)
	picture.fill(Color.DARK_RED)
	picture.save_png("res://front.png")
	var title := dock.title.title()
	title.picture = "res://front.png"
	title.game_logos = true
	await get_tree().create_timer(Dock.STORY_SAVED_EVERY_S + 0.5).timeout
	var written: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	_check("a title is written by itself: %s" % JSON.stringify(written), written == {"format": 1.0, "picture": "front.png", "skip": ["logos"]})
	_check("  and its picture is in the mod now", FileAccess.file_exists(ModFiles.folder() + "/front.png") and title.picture == ModFiles.folder() + "/front.png")
	await get_tree().create_timer(1.1).timeout # (a file's time is in seconds)
	var by_hand := FileAccess.open(file, FileAccess.WRITE)
	by_hand.store_string('{"format": 1, "note": "mine", "picture": "front.png", "skip": ["opening", "ending"]}')
	by_hand.close()
	title = dock.title.title()
	_check("  one written by hand opens as it is", title.picture.ends_with("front.png") and title.game_opening and title.game_ending)


func _has_field(part: Resource, field: String) -> bool:
	return part.get_property_list().any(func(p: Dictionary) -> bool: return p.name == field)


# Cells that differ by a quarter turn have one part, and it is where the file has it once the game has turned it
func _turned_cells() -> void:
	const FILE := "res://corners.glb"
	const POINT := 8 # bytes
	_check("a map of the same corner four times", MadeMap.write_corners(FILE) == OK)
	var map := MapFile.of(FILE)
	_check("  has one part, turned", map.problem == "" and map.records.size() == 4 and map._parts.size() == 1
			and map.records.map(func(block: Dictionary) -> int: return block.turn).all(func(turn: int) -> bool:
				return map.records.filter(func(block: Dictionary) -> bool: return block.turn == turn).size() == 1))
	var faces := MapFaces.new(ProjectSettings.globalize_path(FILE))
	var points: PackedByteArray = map._parts.keys()[0][0].point_bytes
	var right := true
	for number in map.records.size():
		var block: Dictionary = map.records[number]
		var wanted := {}
		for face in faces.cells[Vector3i(block.cell[0], block.cell[1], block.cell[2])].drawn:
			for point in face.points:
				wanted[Vector3i((point - Vector3(block.position[0], block.position[1], block.position[2])).round())] = true
		for at in range(0, points.size(), POINT):
			var point := Vector3i(points.decode_s16(at), points.decode_s16(at + 2), points.decode_s16(at + 4))
			for i in block.turn: # (quarter_turn_matrices)
				point = Vector3i(-point.z, point.y, point.x)
			right = right and wanted.erase(point)
		right = right and wanted.is_empty() and map.blocks[number * 12 + 3] == block.turn
	_check("  and all is where the file has it", right)


# What is seen in a mirrored node has its front, and its normals, on the side the file has them
func _mirrored_node() -> void:
	const FILE := "res://mirrored.glb"
	_check("a map in a mirrored node", MadeMap.write_mirrored(FILE) == OK)
	var faces := MapFaces.new(ProjectSettings.globalize_path(FILE))
	var fronts := []
	for cell: MapFaces.Cell in faces.cells.values():
		for face in cell.drawn:
			var front := MapFaces.normal_of(face)
			if not fronts.any(func(other: Vector3) -> bool: return other.is_equal_approx(front)):
				fronts.append(front)
			_check("  a normal is on its face's front", front.dot(face.normals[0]) > 0.99)
	# (the game's y and z are the other way around)
	_check("  the floor looks up and the wall forward", fronts.size() == 2
			and fronts.any(func(front: Vector3) -> bool: return front.is_equal_approx(Vector3.UP * -1))
			and fronts.any(func(front: Vector3) -> bool: return front.is_equal_approx(Vector3(0, 0, -1))))


# An area the game does not have, with a map of the test's own, things in it, and the game played there
func _own_area(dock: Dock) -> void:
	_turned_cells()
	_mirrored_node()
	_check("a map is made", MadeMap.write(MAP) == OK)
	const SEE_THROUGH := 2
	var words := range(0, MapFile.of(MAP).drawn.size() - 1, 2)
	_check("  whose water shows what is under it", words.any(func(at: int) -> bool: # (the third palette's faces)
			return MapFile.of(MAP).drawn.decode_u16(at) == (480 + 2) << 6 and MapFile.of(MAP).drawn[at + 9] == SEE_THROUGH))
	_check("  and is not a hole", _palette(MapFile.of(MAP).pictures, 482)[1] != 0)
	var key := dock.new_area(MAP)
	await _frames(5)
	var area := dock.current_area()
	_check("  and an area with it", key == "hall" and area.own and area.key == key and area._map != null)
	_check("  in the dock's list", range(dock._areas.item_count).any(func(item: int) -> bool: return dock._areas.get_item_metadata(item) is String and dock._areas.get_item_metadata(item) == key))
	var start := area.get_node("Start") as Marker3D
	_check("  the player comes in on its floor", absf(area.distance_along(start.position + Vector3.UP, Vector3.DOWN) - 1.0) < 0.01)
	var of_the_disc := AreaChanges.scene_of(17, {})
	_check("  its settings are in the Inspector, and none in an area of the disc's", _has_setting(area, "map_file")
			and not _has_setting(of_the_disc, "map_file") and _has_setting(of_the_disc, "events_off") and not _has_setting(area, "events_off"))
	of_the_disc.brightness = 0.5
	of_the_disc.sight = 2.0
	var lit := AreaChanges.of_scene(of_the_disc, PackedStringArray())
	_check("  one of the disc's can be lit otherwise", lit == {"format": 1, "area": 17, "lighting": {"light_percent": [50, 50, 50], "sight_percent": 200}})
	of_the_disc.free()
	of_the_disc = AreaChanges.scene_of(17, lit)
	_check("  and is again when it is opened", is_equal_approx(of_the_disc.brightness, 0.5) and is_equal_approx(of_the_disc.sight, 2.0))
	of_the_disc.free()
	area.title = "MADE UP HALL"
	var picture := Image.create_empty(300, 200, false, Image.FORMAT_RGB8)
	picture.fill_rect(Rect2i(100, 50, 100, 100), Color.ORANGE)
	picture.save_png("res://title.png")
	area.title_file = "res://title.png"
	area.light_colour = Color(1.0, 0.25, 0.25)
	area.brightness = 2.0
	area.sight = 0.5
	var floor := start.position
	var lamp := dock.add_light(area, floor + Vector3(3, 1, 0))
	lamp.reach = 2.5
	lamp.light_colour = Color(1.0, 0.5, 0.0)
	var chest := dock.add_record(area, _choice(dock, "Object: Object 0"), floor + Vector3(1, 0, -3))
	var sword := dock.add_record(area, _choice(dock, "Item: SHORT SWORD (0)"), floor + Vector3(-1, 0, -3))
	var guardian := dock.add_creature_from(area, 1, 10, floor + Vector3(4, 0, -4.5))
	await _frames(3)
	_check("  things are put in it", chest._visual is MeshInstance3D and sword._visual is MeshInstance3D and guardian.title() == "GUARDIAN"
			and guardian._visual is MeshInstance3D)
	var warp := dock.add_record(area, _choice(dock, "Object: Object 1"), floor + Vector3(0, 0, -4))
	warp.set("leads_to_area", "17 Screeching Area")
	warp.set("leads_to_place", Vector3(316.72, -262.144, -256.9))
	warp.set("leads_to_heading", 90.0)
	_check("  a warp leads on from it", warp.leads_to == {"area": 17, "position": [316720, 262144, 256900], "heading": 1024}
			and warp.get("leads_to_area").begins_with("17 ") and warp.get("leads_to_heading") == 90.0
			and _has_setting(warp, "leads_to_place") and not _has_setting(chest, "leads_to_area"))
	EditorInterface.save_scene()
	await _frames(2)
	var json := AreaChanges.read(ModFiles.area_file(key))
	_check("  as the mod has it", json.added.objects[1].leads_to.area == 17.0)
	_check("  and all is in the mod", json.new_area.map_file == MAP and json.new_area.name == "MADE UP HALL" and not json.has("area") and json.added.objects[0].type == 0.0
			and json.added.creatures[0].size() == 3 and json.added.items[0].item == 0.0 and json.added.creatures[0].type is String)
	_check("  its light", json.new_area.light_percent == [200.0, 50.0, 50.0] and json.new_area.sight_percent == 50.0
			and json.lighting == {"places": [{"position": Space.position_to_game(floor + Vector3(3, 1, 0)).map(func(part: int) -> float: return part),
				"reach": 2500.0, "fade": 4000.0, "light_percent": [100.0, 50.0, 0.0]}]})
	var title := FileAccess.get_file_as_bytes(ModFiles.area_folder(key) + "/title.bin")
	_check("  its title picture, black but for the middle", title.size() == 0x8000 + 128 + 16 and title.decode_u16(0) == 560 and title[64] == title[65]
			and title[64 + 128 * 128 + 64] != title[64]) # (a last row and the end after the first 32 KB)
	_check("  with its map", ["blocks", "drawn", "walked", "pictures"].all(func(file: String) -> bool:
			return FileAccess.file_exists("%s/%s.bin" % [ModFiles.area_folder(key), file])))
	var again := AreaChanges.scene_of(key, json)
	_check("  made again from the mod, the same", AreaChanges._whole(AreaChanges.of_scene(again, PackedStringArray())) == AreaChanges._whole(json))
	again.free()
	dock.new_area(MAP)
	await _frames(5)
	_check("  another has a name of its own", dock.current_area().key == "hall_2")
	await _numbered_area(dock, json)
	dock.open_area(key)
	await _frames(5)
	var said := PackedStringArray()
	dock.game.told.connect(func(line: String) -> void: said.append(line), CONNECT_DEFERRED)
	EditorInterface.get_editor_viewport_3d().get_camera_3d().global_transform = Transform3D(Basis.IDENTITY, floor + Vector3.UP * 1.5)
	dock.play_here(["--headless", "--no-audio", "--max-vblanks", "600"])
	var end := Time.get_ticks_msec() + PLAY_S * 1000
	while dock.game.is_running() and Time.get_ticks_msec() < end:
		await _frames(1)
	await _frames(3)
	var all := "\n".join(said)
	_check("  and the game is played there", all.contains("Teleported: area 100 at") and all.contains("area 100 is new: my-mod/hall") and not all.contains("left out"))
	print(all)
	dock.game.stop()


# The map of one of the disc's areas changed: blocks taken out, moved and copied, one of another area's, and a glTF file's map
func _reshaped(dock: Dock) -> void:
	dock.open_area(7 if AreaChanges.read(ModFiles.area_file(7)).is_empty() else 5)
	await _frames(5)
	var other := dock.current_area()
	var theirs: Record = other.records().filter(func(record: Record) -> bool: return record.list == "blocks" and record._visual is MeshInstance3D)[0]
	var pasted := theirs.duplicate() as Record
	var creature: Record = other.records().filter(func(record: Record) -> bool: return record.list == "creatures")[0]
	var kind_there := creature.title()
	var their_creature := creature.duplicate() as Record
	dock.open_area(17)
	await _frames(5)
	var area := dock.current_area()
	var blocks: Array = area.records().filter(func(record: Record) -> bool: return record.list == "blocks")
	_check("the map of an area is locked until it is to be edited", not area.is_map_edited() and blocks[0].has_meta(Area.LOCKED))
	area.let_map_be_edited(true)
	_check("  and then it is not", area.is_map_edited() and not blocks[0].has_meta(Area.LOCKED))
	var before := AreaChanges.read(ModFiles.area_file(17))
	var gone: int = blocks[0].index
	blocks[0].free()
	var moved: Record = blocks[1]
	moved.position += Vector3(4.2, 0.1, 0)
	moved.rotation.y += PI / 2 + 0.1
	await _frames(2)
	_check("  a block stays on the cells", Space.on_cells(moved.position).is_equal_approx(moved.position)
			and moved.position.is_equal_approx(Space.position_to_godot(moved.disc_values().position) + Vector3(4.096, 0.128, 0)))
	var folder := area.folder("blocks")
	var copy := (blocks[2] as Record).duplicate() as Record
	for one: Record in [copy, pasted]:
		folder.add_child(one, true)
		one.owner = area
	copy.position += Vector3(0, 0, 40.96)
	pasted.position = copy.position + Vector3(4.096, 0, 0)
	area.folder("creatures").add_child(their_creature, true)
	their_creature.owner = area
	their_creature.position = pasted.position
	var piece := dock.add_piece(area, MAP, Vector3(311.0, -262.1, -300.0))
	await _frames(3)
	_check("  one of another area's is drawn as it is there", pasted.copy_of == theirs.index and pasted.from_area == other.number and pasted._visual is MeshInstance3D)
	_check("  a creature of another area's stays what it is", their_creature.title() == kind_there and their_creature.all_values().type is String)
	var stand: Vector3 = piece.position + MapFile.of(MAP).floor_near_middle() - MapFile.ORIGIN
	_check("  a file's map is on the cells, and has a floor", Space.on_cells(piece.position).is_equal_approx(piece.position)
			and absf(area.distance_along(stand + Vector3.UP, Vector3.DOWN) - 1.0) < 0.01)
	EditorInterface.save_scene()
	await _frames(2)
	var json := AreaChanges.read(ModFiles.area_file(17))
	var added: Array = json.added.blocks
	_check("  all is in the mod", json.removed.blocks == [float(gone)] and json.changed.blocks.size() == 1
			and json.changed.blocks[str(moved.index)].turn == float(int(moved.disc_values().turn) + 1 & 3)
			and added.size() == 2 and added[0] == {"copy_of": float(copy.copy_of), "position": added[0].position}
			and added[1].from_area == float(other.number) and added[1].copy_of == float(theirs.index))
	_check("  and the file's map with it", json.pieces.size() == 1 and json.pieces[0].map_file == MAP
			and FileAccess.file_exists("%s/%s/walked.bin" % [ModFiles.folder(), json.pieces[0].files]))
	var again := AreaChanges.scene_of(17, json)
	_check("  made again from the mod, the same", AreaChanges._whole(AreaChanges.of_scene(again, PackedStringArray())) == AreaChanges._whole(json))
	again.free()
	AreaChanges.write(ModFiles.area_file(17), before)


# An area of the mod's own with no map but blocks of the game's
func _pasted_together(dock: Dock) -> void:
	var from := AreaChanges.scene_of(17, {})
	var theirs: Array = from.records().filter(func(record: Record) -> bool: return record.list == "blocks").slice(0, 3)
	var key := dock.new_area("")
	await _frames(5)
	var area := dock.current_area()
	_check("an area without a map is new", key != "" and area.key == key and area._get_configuration_warnings().size() == 1)
	for record: Record in theirs:
		var block := record.duplicate() as Record
		area.folder("blocks").add_child(block, true)
		block.owner = area
	from.free()
	EditorInterface.save_scene()
	await _frames(2)
	var json := AreaChanges.read(ModFiles.area_file(key))
	_check("  it is made of the game's blocks", json.added.blocks.size() == 3
			and json.added.blocks.all(func(block: Dictionary) -> bool: return block.from_area == 17.0) and area._get_configuration_warnings().is_empty())


# One made before areas had names: it opens, saves and is made as it was
func _numbered_area(dock: Dock, like: Dictionary) -> void:
	var older := {"format": 1, "area": 7, "new_area": like.new_area.duplicate(), "names": {"areas": {"7": "OLDER HALL"}}}
	older.new_area.erase("name")
	AreaChanges.write(ModFiles.area_file(7), older)
	dock.open_area(7)
	await _frames(5)
	var area := dock.current_area()
	_check("  one with a number still opens", area.number == 7 and area.key == "" and area.own and area.title == "OLDER HALL")
	EditorInterface.save_scene()
	await _frames(2)
	_check("  and is saved as it was", AreaChanges.read(ModFiles.area_file(7)) == JSON.parse_string(JSON.stringify(older))
			and FileAccess.file_exists(ModFiles.folder() + "/files/COM/FDAT.T/0071.bin"))


# The colours the images of an area put in a row of the video memory
func _palette(images: PackedByteArray, row: int) -> Array:
	const HEADER := 16
	var at := 0
	while images.decode_u16(at) != 0xFFFF:
		var bytes := images.decode_u16(at + 4) * images.decode_u16(at + 6) * 2
		if images.decode_u16(at + 2) == row:
			return range(at + HEADER, at + HEADER + bytes, 2).map(func(colour: int) -> int: return images.decode_u16(colour))
		at += HEADER + bytes
	return [0, 0]


func _has_setting(area: Node, named: String) -> bool:
	return area.get_property_list().any(func(p: Dictionary) -> bool: return p.name == named and p.usage & PROPERTY_USAGE_EDITOR)


func _choice(dock: Dock, text: String) -> Dictionary:
	for item in dock._what.item_count:
		if dock._what.get_item_text(item).begins_with(text):
			return dock._what.get_item_metadata(item)
	return {}


# The mod as one file: Zeptar installs it from a mods folder of its own and runs its script
func _package(dock: Dock) -> void:
	var folder := ProjectSettings.globalize_path("res://.package_test")
	DirAccess.make_dir_recursive_absolute(folder)
	dock.make_package(folder + "/shared by someone.stmod")
	_check("the mod is made one file", FileAccess.file_exists(folder + "/shared by someone.stmod"))
	var said := PackedStringArray()
	var hear := func(line: String) -> void: said.append(line)
	dock.game.told.connect(hear, CONNECT_DEFERRED)
	dock.game.play(17, [316720, 260544, 256900], 1156, folder, ["--headless", "--no-audio", "--max-vblanks", "600"])
	var end := Time.get_ticks_msec() + PLAY_S * 1000
	while dock.game.is_running() and Time.get_ticks_msec() < end:
		await _frames(1)
	await _frames(3)
	var all := "\n".join(said)
	_check("  which Zeptar installs", all.contains("installed as my-mod") and FileAccess.file_exists(folder + "/my-mod/maps/017.json"))
	dock.game.stop()


func _find(area: Area, list: String, index: int) -> Record:
	for record in area.records():
		if record.list == list and record.index == index:
			return record
	return null


func _first(area: Area, list: String) -> int:
	return range(area.area_data().count(list)).filter(func(index: int) -> bool: return area.area_data().has(list, index))[0]


func _shows(record: Record, field: String) -> bool:
	return record.get_property_list().any(func(p: Dictionary) -> bool: return p.name == field and p.usage & PROPERTY_USAGE_EDITOR)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	_checked += 1
	_failed += int(not ok)
	print("%s %s" % ["ok  " if ok else "FAIL", what])


# Six times what a model of one part with GT3 faces holds; the disc's own go around so that it is below 0
func _volume(model: PackedByteArray) -> float:
	const FACE := 24
	var body := model.decode_u32(8) + 12
	var out := 0.0
	for face in model.decode_u16(body + 0x1A):
		var at := body + model.decode_u32(body + 0x10) + face * FACE + 14
		var corners := [0, 4, 8].map(func(corner: int) -> Vector3:
				var point := body + model.decode_u32(body) + model.decode_u16(at + corner)
				return Vector3(model.decode_s16(point), model.decode_s16(point + 2), model.decode_s16(point + 4)))
		out += corners[0].dot(corners[1].cross(corners[2]))
	return out
