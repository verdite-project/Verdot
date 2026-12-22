## How the API's classes reach the game. In Zeptar the scripts' main loop (scripts_main.gd) has `host`, the game's one
## function for scripts (port/include/port/scripts.h); in the editor there is none, and nothing happens.
extends RefCounted


## The game's function `name` with `args`; null when not in the game, or when the game refused (the log says why)
static func ask(name: String, args: Array = []) -> Variant:
	var loop := Engine.get_main_loop()
	var host: Variant = loop.get("host") if loop != null else null
	if not host is Callable:
		return null
	return host.callv([name] + args)


static func number(name: String, args: Array = []) -> int:
	var answer: Variant = ask(name, args)
	return answer if answer is int else 0


static func text(name: String, args: Array = []) -> String:
	var answer: Variant = ask(name, args)
	return answer if answer is String else ""


static func yes(name: String, args: Array = []) -> bool:
	return ask(name, args) == true


static func place(name: String, args: Array = []) -> Vector3:
	var answer: Variant = ask(name, args)
	return answer if answer is Vector3 else Vector3()


## The numbers of "12,5,7,"
static func numbers(name: String, args: Array = []) -> Array[int]:
	var out: Array[int] = []
	for part in text(name, args).split(",", false):
		out.append(part.to_int())
	return out


## The scripts' main loop in the game, null in the editor
static func scripts() -> Object:
	var loop := Engine.get_main_loop()
	return loop if loop != null and loop.get("host") is Callable else null


# The game's turns are 4096 to a circle. The player's grow to the left, as Godot's do, and creatures' to the right.

static func degrees_of(turn: int, clockwise: bool) -> float:
	return wrapf(turn * (-360.0 if clockwise else 360.0) / 4096.0, -180.0, 180.0)


static func turn_of(degrees: float, clockwise: bool) -> int:
	return posmod(roundi(degrees * (-4096.0 if clockwise else 4096.0) / 360.0), 4096)
