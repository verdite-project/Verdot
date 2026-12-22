## Magic the player casts.
class_name ZeptarCast
extends RefCounted

## Its number, 0 to 17
var magic := 0
## The magic points it is about to take, which may be changed (the player has enough for what the game asks; no more than
## there are is taken)
var cost := 0:
	set(to):
		cost = clampi(to, 0, 32767)
