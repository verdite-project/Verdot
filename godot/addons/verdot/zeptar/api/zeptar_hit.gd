## Hit points about to be lost.
class_name ZeptarHit
extends RefCounted

## The creature hurt; null: the player is
var creature: ZeptarCreature
## How many: change it for more, fewer or none
var damage := 0:
	set(to):
		damage = clampi(to, 0, 32767)
## The player's magic, not the weapon
var by_magic := false
## The weapon in the right hand then, -1 none
var weapon := -1
