## How Zeptar's creatures are told what "people" in a mod's story.json has them do. One that fights acts as the game has it.
extends "../../story/story_people.gd"


func _notices(creature: Object) -> bool:
	return creature.noticed


# (it both turns and says that its action is to stand)
func _stand_by(creature: Object) -> void:
	if creature.player_distance < TALKING:
		creature.face_player()
	creature.stand()


func _go(creature: Object, to: Vector3) -> bool:
	return creature.walk_to(to)


func _go_to_player(creature: Object, run: bool) -> bool:
	return creature.run_to_player() if run else creature.walk_to_player()
