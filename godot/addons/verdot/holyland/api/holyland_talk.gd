## The player used an enemy or one of the game's people: spoke to them, or tried to.
class_name HolylandTalk
extends RefCounted

var enemy: HolylandEnemy
## Whether they say what the game has for them; false from the start when it has nothing
var game_talks := false
