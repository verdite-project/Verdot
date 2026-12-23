## What the creatures under "people" in a mod's story.json do instead of what the game has them do: stand, walk a path, wander or
## follow the player, until they fight. Told each time one is about to choose its next action.
extends RefCounted

const NEAR := 0.6          # metres: it is there
const TALKING := 4.0       # one that stands looks at the player from so near
const FOLLOWS_AT := 2.5
const RUNS_AFTER := 8.0    # one that follows runs when it is so far behind

var _angry := {}   # handle -> true: it was hurt, and fights
var _homes := {}   # handle -> where it was first seen
var _goals := {}   # handle -> where one that wanders goes now
var _places := {}  # handle -> which place of its path it goes to


func forget() -> void:
	for all: Dictionary in [_angry, _homes, _goals, _places]:
		all.clear()


## `person`: its entry in story.json. `path`: its places in metres
func choose(creature: ZeptarCreature, person: Dictionary, path: Array) -> void:
	if fights(creature, person): # (as the game has it)
		return
	match person.does:
		"stand": _stand(creature)
		"walk": _walk(creature, path)
		"wander": _wander(creature, person.reach / 1000.0)
		"follow": _follow(creature)


func hurt(creature: ZeptarCreature) -> void:
	_angry[creature.handle] = true


func fights(creature: ZeptarCreature, person: Dictionary) -> bool:
	match person.fights:
		"when_near": return creature.noticed
		"when_hurt": return _angry.has(creature.handle)
	return false


func _stand(creature: ZeptarCreature) -> void:
	if creature.player_distance < TALKING:
		creature.face_player()
	creature.stand()


func _walk(creature: ZeptarCreature, path: Array) -> void:
	if path.is_empty():
		_stand(creature)
		return
	var next: int = _places.get(creature.handle, 0) % path.size()
	if _is_at(creature, path[next]):
		next = (next + 1) % path.size()
	_places[creature.handle] = next
	if _is_at(creature, path[next]) or not creature.walk_to(path[next]):
		creature.stand()


# (another goal now and then also when it did not come there: there may be a wall)
func _wander(creature: ZeptarCreature, reach: float) -> void:
	var home: Vector3 = _homes.get_or_add(creature.handle, creature.position)
	if not _goals.has(creature.handle) or _is_at(creature, _goals[creature.handle]) or randf() < 0.1:
		_goals[creature.handle] = home + Vector3(randf_range(-reach, reach), 0, randf_range(-reach, reach))
		creature.stand()
	elif not creature.walk_to(_goals[creature.handle]):
		creature.stand()


func _follow(creature: ZeptarCreature) -> void:
	if creature.player_distance <= FOLLOWS_AT:
		_stand(creature)
	elif not (creature.player_distance > RUNS_AFTER and creature.run_to_player()) and not creature.walk_to_player():
		creature.stand()


static func _is_at(creature: ZeptarCreature, place: Vector3) -> bool:
	var way := place - creature.position
	return Vector2(way.x, way.z).length() < NEAR
