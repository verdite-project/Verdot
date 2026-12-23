## A door, a chest, a sign or any other object the player is about to use.
class_name HolylandObjectUse
extends RefCounted

var object: HolylandObject
## Whether the game does what it does with it: false keeps a door shut, a sign unread
var game_uses := true
