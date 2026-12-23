## The game, as a mod's scripts see it: `game` in each behaviour.
class_name HolylandGame
extends RefCounted

const GameLink := preload("game_link.gd")


## A line shown over the game for `seconds`
func notice(text: String, seconds := 4.0) -> void:
	GameLink.ask("notice", [text, seconds])


## Shows words in the game's message box, typed out as its people's are, the game held still; they go on over as many pages as they
## need. `await game.say("...")` carries on once the player has read them. Those asked for at once are shown one after another.
func say(words: String) -> void:
	await choose(words)


## The same with choices under the end of the words (16 at most, a line each). Gives the place of the one the player takes, from 0; -1
## when they close it with none: `if await game.choose("Pray?", ["Yes", "No"]) == 0:`. A save loaded or the scripts reloaded
## meanwhile: it never comes back.
func choose(words: String, choices: PackedStringArray = []) -> int:
	var scripts := GameLink.scripts()
	if scripts == null:
		return -1
	return await scripts.talk(words, "\n".join(choices))


## Holds the game still until the player presses a button, and says which: "up", "down", "left", "right", "accept" or "back". For a menu of
## the mod's own, made of show_picture and show_text: a loop that asks again and again holds the game all the while, and lets it go on when
## it asks no more. "" when the player is not in play or another menu asks: the loop has to end then. A save loaded meanwhile: it never
## comes back.
func next_button() -> String:
	var scripts := GameLink.scripts()
	return "" if scripts == null else await scripts.next_button()


## A line in the game's log
func log(text: String) -> void:
	GameLink.ask("log", [text])


## Gives the player `count` of an item (one of a weapon or worn item): a HolylandItem of the mod's, a name
## ("my-mod/blood_gem"), or the number of one of the game's own. False when there is no such item now.
func give(item: Variant, count := 1) -> bool:
	return GameLink.ask("give", [item_name(item), count]) == true


## How many of an item the player carries
func count_of(item: Variant) -> int:
	var count: Variant = GameLink.ask("count_of", [item_name(item)])
	return count if count is int else 0


## Takes them away; false, and none are taken, when the player has fewer
func take(item: Variant, count := 1) -> bool:
	return GameLink.yes("take", [item_name(item), count])


## How many of an item the player can carry: 1 of a weapon or what is worn, 99 of others, 0 when there is no such item
func most_of(item: Variant) -> int:
	return GameLink.number("item_most", [item_name(item)])


## What the menus call an item
func item_title(item: Variant) -> String:
	return GameLink.text("item_title", [item_name(item)])


## What the menus call a magic: "my-mod/blood_bolt", or a number of the game's own
func magic_title(magic: Variant) -> String:
	return GameLink.text("magic_title", [str(magic)])


## The map the player is in, by its number now
func map() -> int:
	var number: Variant = GameLink.ask("map")
	return number if number is int else -1


## What the automap calls a map; "" when it has no name
func map_title(of: int) -> String:
	return GameLink.text("map_title", [of])


## Takes the player to a place (metres, where the feet stand), with the game's own fade when it is in another map. heading: degrees, 0
## looks to -Z, as a Godot camera does. False while the player is on the way to another map already.
func warp(to_map: int, place: Vector3, heading := 0.0) -> bool:
	return GameLink.yes("warp", [to_map, place, GameLink.turn_of(heading)])


## The same to where one comes into a map: its start
func enter(to_map: int) -> bool:
	return GameLink.yes("enter", [to_map])


## Shows an effect at a place, flying in a direction if it is one that flies: a number of the game's own ("40"), or one of a mod's
## ("my-mod/blood_star"). It is only seen: it hurts nobody. False when there is no room for more.
func show_effect(effect: Variant, at: Vector3, toward := Vector3.FORWARD) -> bool:
	return GameLink.yes("show_effect", [str(effect), at, toward])


## The enemies, and the game's people, alive in play now
func enemies() -> Array[HolylandEnemy]:
	var out: Array[HolylandEnemy] = []
	for handle in GameLink.text("enemies").split(",", false):
		out.append(HolylandEnemy.new(int(handle)))
	return out


## Brings an enemy of the map's into play, or back from death: by its number (the one Verdot's map gives it; HolylandEnemy.number).
## `at` is where, in metres, and it faces the player from there; left out, it comes where it belongs, or where it was last brought.
## Its model may take a moment to load, and on_enemy_appeared tells when it has come. False when the map has none of that number, or
## it is in play already. For one that waits for this, choose "When a script starts it" for "Start" on Verdot's map.
func spawn(number: int, at: Variant = null) -> bool:
	return GameLink.yes("spawn", [number] if at == null else [number, at])


## An object of a map's, by its row there (the number Verdot's map gives it); of the map the player is in when none is given
func object(row: int, in_map := -1) -> HolylandObject:
	return HolylandObject.new((map() if in_map < 0 else in_map) * HolylandObject.ROWS + row)


## All the objects of the map the player is in, hidden and used up ones too
func objects() -> Array[HolylandObject]:
	var out: Array[HolylandObject] = []
	for row in GameLink.number("object_count"):
		out.append(object(row))
	return out


## The game's banks of sounds: those of every map, those of the map the player is in, and the menus'
const SOUND_BANKS: PackedStringArray = ["common", "map", "menu"]


## One of the game's sounds, 0 to 127, of a bank of SOUND_BANKS. volume: percent, for the map's
func play_sound(sound: int, bank := "common", volume := 100) -> void:
	GameLink.ask("play_sound", [bank, sound, volume])


## The same heard from a place, "common" or "map"
func play_sound_at(place: Vector3, sound: int, bank := "common") -> void:
	GameLink.ask("play_sound_at", [bank, sound, place])


## A sound of a mod's own, an .ogg (Vorbis) or .wav by its mod and its place in it: "my-mod/sounds/bell.ogg". loudness: 1 is as the file
## has it. The player's volume counts as for the game's sounds.
func play_file(file: String, loudness := 1.0) -> HolylandSound:
	return HolylandSound.new(GameLink.number("play_file", [file, loudness]))


## The same heard from a place, up to `reach` metres away; `place` of what it gives may be changed to move it
func play_file_at(place: Vector3, file: String, reach := 20.0, loudness := 1.0) -> HolylandSound:
	var sound := HolylandSound.new(GameLink.number("play_file", [file, 0.0]))
	sound.has_place = true
	sound.place = place
	sound.reach = reach
	sound.loudness = loudness
	var scripts := GameLink.scripts()
	if scripts != null:
		scripts.follow(sound)
	return sound


## The disc's music with a number, until the player goes to another map; or a mod's own, "my-mod/music/hall.ogg", over and over in place of the
## game's, also in other maps, until stop_music or a load (loudness and fade, in seconds, are for these; an .ogg's comments LOOPSTART and
## LOOPLENGTH, in samples, say what is repeated). False when there is none.
func play_music(music: Variant, loudness := 1.0, fade := 2.0) -> bool:
	if music is String:
		return GameLink.yes("play_music_file", [music, loudness, fade])
	stop_music(fade)
	return GameLink.yes("play_music", [music])


## Ends a mod's own music: the game's is heard again
func stop_music(fade := 2.0) -> void:
	GameLink.ask("stop_music", [fade])


## The story as the game itself keeps it, bytes that the maps' scripts read and write: one of its 64 flags. For a mod's own, use `save`.
func story_flag(number: int) -> int:
	return GameLink.number("story", ["flag", number])


func set_story_flag(number: int, to := 1) -> void:
	GameLink.ask("set_story", ["flag", number, to])


## One of the story's 1024 values
func story_value(number: int) -> int:
	return GameLink.number("story", ["value", number])


func set_story_value(number: int, to: int) -> void:
	GameLink.ask("set_story", ["value", number, to])


## One of a map's own 64 flags; of the map the player is in when none is given
func map_flag(number: int, of_map := -1) -> int:
	return GameLink.number("story", ["map", map() if of_map < 0 else of_map, number])


func set_map_flag(number: int, to := 1, of_map := -1) -> void:
	GameLink.ask("set_story", ["map", map() if of_map < 0 else of_map, number, to])


## Runs a script of the map the player is in, as a switch or a trigger does. False when it runs already.
func run_script(script: int) -> bool:
	return GameLink.yes("run_script", [script])


func script_running(script: int) -> bool:
	return GameLink.yes("script_running", [script])


## Opens the screen of one of the game's traders, 0 to 4
func open_trade(trader: int) -> void:
	GameLink.ask("open_screen", ["trade", trader])


## Opens the smith's screen
func open_smith() -> void:
	GameLink.ask("open_screen", ["smith", 0])


## Opens the screen to save, as a save point does
func open_save() -> void:
	GameLink.ask("open_screen", ["save", 0])


## The game is over: its ending, unless a mod's title.json skips it, and then the title
func play_ending() -> void:
	GameLink.ask("leave_game", ["ending"])


## The same without the ending. What was not saved is lost.
func return_to_title() -> void:
	GameLink.ask("leave_game", ["title"])


## The picture is seen from `place`, towards `looks_at`, and no longer from the player's eyes; they stand still and nothing hurts them.
## seconds: how long the camera takes to go there from where it is; 0: it is there at once. The game goes on meanwhile:
## `game.film(a, b); game.film(c, d, 4.0); await game.wait(4.0); game.end_film()`. It ends by itself when the player is taken elsewhere, at a
## load, and a minute after its last shot. False while a
## scene of the game's own holds the player.
func film(place: Vector3, looks_at: Vector3, seconds := 0.0) -> bool:
	var way := looks_at - place
	var heading := rad_to_deg(atan2(-way.x, -way.z))
	var down := rad_to_deg(atan2(-way.y, Vector2(way.x, way.z).length()))
	return GameLink.yes("film", [place, GameLink.turn_of(heading), GameLink.turn_of(down), roundi(seconds * 1000.0)])


## The picture is the player's own again
func end_film() -> void:
	GameLink.ask("end_film")


## The game's own HUD: false takes it away, for a mod that shows its own (show_picture, show_text). Shown again when a game is begun or loaded
func show_hud(shown: bool) -> void:
	GameLink.ask("show_hud", [shown])


func is_filming() -> bool:
	return GameLink.yes("is_filming")


## A signal after `seconds` of game time (await game.wait(2.0)). A wait ends without it when the player leaves the
## map, a save is loaded or the scripts are reloaded: carry on from `save` in on_loaded.
func wait(seconds: float) -> Signal:
	var scripts := GameLink.scripts()
	if scripts == null:
		return Signal()
	return scripts.wait(seconds)


## The game's name of an item: "my-mod/blood_gem", or "23" for one of the game's own
static func item_name(item: Variant) -> String:
	if item is HolylandItem:
		if item.changes_the_game_s:
			return str(item.like)
		var path: String = item.resource_path # res://mods/<mod>/items/<id>.tres
		return "%s/%s" % [path.trim_prefix("res://mods/").get_slice("/", 0), path.get_file().get_basename()]
	return str(item)
