## Shares of the game's light as the Inspector shows them, a colour and a brightness, and as the mod's files have them: how much
## there is of the red, green and blue, in percent
@tool
extends RefCounted

const AS_IT_IS := [100, 100, 100]
const MOST := 400


static func percent(colour: Color, brightness: float) -> Array:
	return [colour.r, colour.g, colour.b].map(func(part: float) -> int: return clampi(roundi(part * brightness * 100), 0, MOST))


## [colour, brightness]
static func shown(of: Array) -> Array:
	var brightness := maxf(of.max(), 1.0) / 100.0
	return [Color(of[0] / 100.0 / brightness, of[1] / 100.0 / brightness, of[2] / 100.0 / brightness), brightness]
