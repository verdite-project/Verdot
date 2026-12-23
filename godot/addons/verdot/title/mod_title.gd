## A mod's title in the Inspector: what is seen and heard before its game begins, and what of the game's own around it is left out.
## The mod's title.json has it.
@tool
extends Resource

const FORMAT := 1
const LOGOS := "logos"
const OPENING := "opening"
const ENDING := "ending"

## Shown behind Press Start and the menu. Any size; what is wider or taller than 4:3 is cut off. A file from outside the mod is copied into it.
@export_file("*.png") var picture := ""
## Over and over while the title is shown. A file from outside the mod is copied into it.
@export_file("*.ogg", "*.wav") var music := ""
@export_range(0, 200, 1, "suffix:%") var loudness := 100

@export_group("Leave Out")
## The logos and movies before the title
@export var game_logos := false
## What the game shows between New Game and its beginning
@export var game_opening := false
## What the game shows after its end
@export var game_ending := false

var _kept := {} # whatever else the file has


## folder: the mod's, which the file's paths begin in
func take(from: Dictionary, folder: String) -> void:
	_kept = from.duplicate(true)
	picture = _whole(from.get("picture", ""), folder)
	music = _whole(from.get("music", ""), folder)
	loudness = int(from.get("loudness", 100))
	var skip: Variant = from.get("skip", [])
	var skipped: Array = skip if skip is Array else []
	game_logos = LOGOS in skipped
	game_opening = OPENING in skipped
	game_ending = ENDING in skipped


## {} when nothing is another than the game's
func to_json(folder: String) -> Dictionary:
	var out := _kept.duplicate(true)
	for field: String in ["picture", "music", "loudness", "skip"]:
		out.erase(field)
	if picture != "":
		out.picture = picture.trim_prefix(folder + "/")
	if music != "":
		out.music = music.trim_prefix(folder + "/")
		if loudness != 100:
			out.loudness = loudness
	var skip := []
	for left_out: Array in [[game_logos, LOGOS], [game_opening, OPENING], [game_ending, ENDING]]:
		if left_out[0]:
			skip.append(left_out[1])
	if not skip.is_empty():
		out.skip = skip
	out.erase("format")
	return {} if out.is_empty() else {"format": FORMAT}.merged(out)


static func _whole(path: Variant, folder: String) -> String:
	return folder.path_join(path) if path is String and path != "" else ""
