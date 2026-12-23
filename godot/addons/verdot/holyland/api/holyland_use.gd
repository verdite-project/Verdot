## A carried item the player is about to use.
class_name HolylandUse
extends RefCounted

## Its name ("my-mod/blood_gem", "6")
var item := ""
## Whether one is taken away
var used_up := false
## true: it is not used, and nothing happens
var refused := false
