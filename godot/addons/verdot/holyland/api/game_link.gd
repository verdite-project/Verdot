## How the API's classes reach the game. In Holyland the scripts' main loop (scripts_main.gd) has `host`, the game's
## one function for scripts (port/include/port/verdot.h); in the editor there is none, and nothing happens.
extends RefCounted


## The game's function `name` with `args`; null when not in the game
static func ask(name: String, args: Array = []) -> Variant:
	var loop := Engine.get_main_loop()
	var host: Variant = loop.get("host") if loop != null else null
	if not host is Callable:
		return null
	return host.callv([name] + args)


## The scripts' main loop in the game, null in the editor
static func scripts() -> Object:
	var loop := Engine.get_main_loop()
	return loop if loop != null and loop.get("host") is Callable else null


## Of a function that answers a whole number, 0 when not in the game
static func number(name: String, args: Array = []) -> int:
	var answer: Variant = ask(name, args)
	return answer if answer is int else 0


## Of one that answers true or false
static func yes(name: String, args: Array = []) -> bool:
	return ask(name, args) == true


static func text(name: String, args: Array = []) -> String:
	var answer: Variant = ask(name, args)
	return answer if answer is String else ""


## Of one that answers a place, or three numbers of another kind
static func place(name: String, args: Array = []) -> Vector3:
	var answer: Variant = ask(name, args)
	return answer if answer is Vector3 else Vector3()


## Thousandths of a degree, as the game's functions take a heading
static func turn_of(degrees: float) -> int:
	return roundi(wrapf(degrees, -180.0, 180.0) * 1000.0)
