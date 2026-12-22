## The Verdot dock of a Zeptar project
@tool
extends VBoxContainer

const Game := preload("game.gd")

var _said := Label.new()


func _init() -> void:
	name = "Verdot"
	_add_path("Zeptar Program", Game.PROGRAM)
	_add_path("Disc Image", Game.DISC)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_said)


func _ready() -> void:
	_said.text = Game.missing()


func _add_path(title: String, setting: String) -> void:
	var label := Label.new()
	label.text = title
	add_child(label)
	var line := LineEdit.new()
	line.text = Game.path(setting)
	line.text_changed.connect(func(to: String) -> void:
		Game.choose_path(setting, to)
		_said.text = Game.missing())
	add_child(line)
