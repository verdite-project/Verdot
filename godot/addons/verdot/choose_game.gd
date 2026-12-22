## The dock of a project that has no game yet: which one it is for
@tool
extends VBoxContainer

const Games := preload("games.gd")

signal chosen(game: String)


func _init() -> void:
	name = "Verdot"
	var ask := Label.new()
	ask.text = "Which game is this project for? It cannot be changed later: make another project for another game."
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(ask)
	for game: String in Games.GAMES:
		var button := Button.new()
		button.name = game
		button.text = "%s\n%s" % [Games.GAMES[game].title, Games.GAMES[game].about]
		button.pressed.connect(func() -> void: chosen.emit(game))
		add_child(button)
