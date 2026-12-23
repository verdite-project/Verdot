## Magic the player is about to cast.
class_name HolylandCast
extends RefCounted

## Its name ("my-mod/blood_bolt", "12")
var magic := ""
## The MP it takes. With less than that left, it is not cast.
var cost := 0:
	set(to):
		cost = clampi(to, 0, 999)
## true: it is not cast, and nothing is taken
var refused := false
