## How Holyland's creatures are told what "people" in a mod's story.json has them do: those of the mod's kinds that think. One that
## fights goes to the player and strikes with its kind's first melee attack.
extends "../../story/story_people.gd"

const STRIKES_AT := 2.2 # metres


func _notices(creature: Object) -> bool:
	return creature.sees_player


func _fight(creature: Object) -> void:
	if creature.player_distance > STRIKES_AT:
		creature.walk_to_player(creature.player_distance > RUNS_AFTER)
	else:
		creature.attack()


func _go(creature: Object, to: Vector3) -> bool:
	creature.walk_to(to)
	return true


func _go_to_player(creature: Object, run: bool) -> bool:
	creature.walk_to_player(run)
	return true


# (asked each frame it is free: about every eight seconds)
func _gives_up() -> float:
	return 0.002
