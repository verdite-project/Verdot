## The game, as a mod's scripts see it: `game` in each behaviour. Items, areas and creatures' places are the game's own
## numbers, those Verdot shows; places are metres and headings degrees, as in Verdot's areas.
class_name ZeptarGame
extends RefCounted

const GameLink := preload("game_link.gd")


## A line shown over the game
func notice(text: String) -> void:
	GameLink.ask("notice", [text])


## Shows a page in the menu's window, the game held still, and gives the place of the choice the player takes, from 0; -1 when
## it is closed without one: `var taken: int = await game.choose("The Smith", "What will it be?", ["A sword", "Nothing"])`.
## Without choices it is a page to read. Pages asked for at once are shown one after another. As with wait, a save loaded or
## the scripts reloaded meanwhile: it never comes back.
func choose(title: String, words: String, choices: PackedStringArray = []) -> int:
	var scripts := GameLink.scripts()
	var page := GameLink.number("ask_page", [title, words, "\n".join(choices)])
	if scripts == null or page == 0:
		return -1
	return await scripts.answer_of(page)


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


# An item is a number, or the name of one that a mod adds: "my-mod/moon_blade". The numbers of those are others at each
# start: do not keep them in `save`, keep the name.

## Gives the player `count` of an item (99 are the most carried): a number, or "my-mod/moon_blade"
func give(item: Variant, count := 1) -> void:
	GameLink.ask("give", [item, count])


## Takes them away; false, and none are taken, when the player has fewer
func take(item: Variant, count := 1) -> bool:
	return GameLink.yes("take", [item, count])


## How many of an item the player carries
func count_of(item: Variant) -> int:
	return GameLink.number("count_of", [item])


## What the menus call it
func item_name(item: Variant) -> String:
	return GameLink.text("item_name", [item])


## The number at this start of an item a mod adds ("my-mod/moon_blade"), -1 when there is none
func item_number(name: String) -> int:
	var answer: Variant = GameLink.ask("item_number", [name])
	return answer if answer is int else -1


## "my-mod/moon_blade" of an item a mod adds, "" of the disc's own
func item_key(item: int) -> String:
	return GameLink.text("item_key", [item])


## What the menus call one of the player's magics: 0 to 17, or a mod's by number or name, "my-mod/frost"
func magic_name(magic: Variant) -> String:
	return GameLink.text("magic_name", [magic])


## Shows a magic that the player has in a hand ("my-mod/frost", or 0 to 17), let go at a place and flying in a direction. It strikes walls and
## hurts nobody. False when neither hand has it (its pictures are not loaded then) or there is no room for more.
func show_magic(magic: Variant, at: Vector3, toward := Vector3.FORWARD) -> bool:
	return GameLink.yes("show_magic", [magic, at, toward])


## The number at this start of a magic a mod adds ("my-mod/frost"), -1 when there is none
func magic_number(name: String) -> int:
	var answer: Variant = GameLink.ask("magic_number", [name])
	return answer if answer is int else -1


## "my-mod/frost" of a magic a mod adds, "" of the disc's own
func magic_key(magic: int) -> String:
	return GameLink.text("magic_key", [magic])


func attribute_name(which: ZeptarPlayer.Attribute) -> String:
	return GameLink.text("attribute_name", [which])


## The area the player is in
func area() -> int:
	return GameLink.number("area")


## What players read. of: an area's number, or a mod's by name, "my-mod/sunken_hall"
func area_name(of: Variant) -> String:
	return GameLink.text("area_name", [of])


## "my-mod/sunken_hall" of an area a mod adds by name, "" of any other. Its number is another at the next start: keep this.
func area_key(of: int) -> String:
	return GameLink.text("area_key", [of])


## The number at this start of an area by name, -1 when there is none
func area_number(name: String) -> int:
	var answer: Variant = GameLink.ask("area_number", [name])
	return answer if answer is int else -1


## Takes the player to a place where the feet stand, at the next frame, with the game's own fade. to_area: a number, or a
## mod's by name, "my-mod/sunken_hall". heading: degrees, 0 looks to -Z, as a Godot camera does
func warp(to_area: Variant, place: Vector3, heading := 0.0) -> void:
	GameLink.ask("warp", [to_area, place, GameLink.turn_of(heading, false)])


## The same to where one comes into an area of a mod's: the start it has
func enter(to_area: Variant) -> void:
	GameLink.ask("warp", [to_area])


## The creatures in play now
func creatures() -> Array[ZeptarCreature]:
	var out: Array[ZeptarCreature] = []
	for handle in GameLink.numbers("creatures"):
		out.append(ZeptarCreature.new(handle))
	return out


## Brings one of the area's creatures into play, where it belongs: its place in the area's list, or a mod's own by name,
## "my-mod/guard". `at`, in metres, is where it comes instead, facing the player, from where it may walk through all of the area. False
## when there is none or it is in play already. Its model may take a moment to load. In on_area_entered, wait a second first: the area is still being filled.
func spawn(place: Variant, at: Variant = null) -> bool:
	return GameLink.yes("spawn", [place] if at == null else [place, at])


## The items lying about in the area now: its own, what mods put there and what was dropped
func ground_items() -> Array[ZeptarGroundItem]:
	var out: Array[ZeptarGroundItem] = []
	for number in GameLink.numbers("ground_items"):
		out.append(ZeptarGroundItem.new(number))
	return out


## An object of an area's: its place in the area's list, or a mod's own by name, "my-mod/gate" (`here` stays false when
## there is none). The area the player is in when none is given.
func object(place: Variant, in_area := -1) -> ZeptarObject:
	var there := area() if in_area < 0 else in_area
	if place is String or place is StringName:
		return ZeptarObject.new(GameLink.number("object_named", [there, str(place)]))
	return ZeptarObject.new(there * ZeptarObject.PLACES + int(place))


## One of the game's sounds; volume: 0 to 128
func play_sound(sound: int, volume := 128) -> void:
	GameLink.ask("play_sound", [sound, volume])


## A sound of a mod's own, an .ogg (Vorbis) or .wav by its mod and its place in it: "my-mod/sounds/bell.ogg". loudness: 1 is as the file
## has it. The player's volume counts as for the game's sounds.
func play_file(file: String, loudness := 1.0) -> ZeptarSound:
	return ZeptarSound.new(GameLink.number("play_file", [file, loudness]))


## The same heard from a place, up to `reach` metres away; `place` of what it gives may be changed to move it
func play_file_at(place: Vector3, file: String, reach := 20.0, loudness := 1.0) -> ZeptarSound:
	var sound := ZeptarSound.new(GameLink.number("play_file", [file, 0.0]))
	sound.has_place = true
	sound.place = place
	sound.reach = reach
	sound.loudness = loudness
	var scripts := GameLink.scripts()
	if scripts != null:
		scripts.follow(sound)
	return sound


## Music of a mod's own over and over, "my-mod/music/hall.ogg", in place of what it had playing before; `fade`: seconds. An .ogg's comments
## LOOPSTART and LOOPLENGTH, in samples, say what is repeated. It goes on in the menus and other areas, until stop_music or a load.
func play_music(file: String, loudness := 1.0, fade := 2.0) -> bool:
	return GameLink.yes("play_music_file", [file, loudness, fade])


func stop_music(fade := 2.0) -> void:
	GameLink.ask("stop_music", [fade])


## The game is over: its ending, unless a mod's title.json skips it, and then the title
func play_ending() -> void:
	GameLink.ask("leave_game", ["ending"])


## The same without the ending. What was not saved is lost.
func return_to_title() -> void:
	GameLink.ask("leave_game", ["title"])


## The picture is seen from `place`, towards `looks_at`, and no longer from the player's eyes; they stand still and nothing hurts them.
## seconds: how long the camera takes to go there from where it is; 0: it is there at once. The game goes on meanwhile:
## `game.film(a, b); game.film(c, d, 4.0); await game.wait(4.0); game.end_film()`. It ends by itself when the player is taken elsewhere, at a
## load, and a minute after its last shot. False when the place is outside the world.
func film(place: Vector3, looks_at: Vector3, seconds := 0.0) -> bool:
	var way := looks_at - place
	var heading := rad_to_deg(atan2(-way.x, -way.z))
	var down := rad_to_deg(atan2(-way.y, Vector2(way.x, way.z).length()))
	return GameLink.yes("film", [place, heading, down, seconds])


## The picture is the player's own again
func end_film() -> void:
	GameLink.ask("end_film")


## The game's own HUD: false takes it away, for a mod that shows its own (show_picture, show_text). Shown again when a game is begun or loaded
func show_hud(shown: bool) -> void:
	GameLink.ask("show_hud", [shown])


func is_filming() -> bool:
	return GameLink.yes("is_filming")


## Whether the player has met a kind of creature, so that the creature book has its page: a mod's with a "book" by name
## ("my-mod/stone_maid"), or a number of the disc's (0 to 150)
func has_met(kind: Variant) -> bool:
	return GameLink.yes("kind_is_met", [kind])


## One of the game's own event flags (0 to 31), which its areas' scripts read; for a mod's own, use `save`
func flag(number: int) -> bool:
	return GameLink.yes("flag", [number])


func set_flag(number: int, on := true) -> void:
	GameLink.ask("set_flag", [number, on])


## A signal after `seconds` of play (await game.wait(2.0)). A wait ends without it when a save is loaded or the scripts
## are reloaded: carry on from `save` in on_loaded.
func wait(seconds: float) -> Signal:
	var scripts := GameLink.scripts()
	return scripts.wait(seconds) if scripts != null else Signal()
