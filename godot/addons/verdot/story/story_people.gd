## What the creatures under "people" in a mod's story.json do instead of what the game has them do: stand, walk a path, wander or
## follow the player, until they fight. Each game's api/story_people.gd extends this with how its creatures are told to.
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


## Tells one that is free to act what to do. `person`: its entry in story.json; `path`: its places, and `reach`, in metres
func choose(creature: Object, person: Dictionary, path: Array, reach: float) -> void:
	if fights(creature, person):
		_fight(creature)
		return
	match person.does:
		"stand": _stand_by(creature)
		"walk": _walk(creature, path)
		"wander": _wander(creature, reach)
		"follow": _follow(creature)


func hurt(creature: Object) -> void:
	_angry[creature.handle] = true


func fights(creature: Object, person: Dictionary) -> bool:
	match person.fights:
		"when_near": return _notices(creature)
		"when_hurt": return _angry.has(creature.handle)
	return false


# ---- The game's own ----

func _notices(_creature: Object) -> bool:
	return false


func _fight(_creature: Object) -> void:
	pass


# False when it cannot
func _go(_creature: Object, _to: Vector3) -> bool:
	return false


func _go_to_player(_creature: Object, _run: bool) -> bool:
	return false


# How likely one that wanders is, each time it is asked, to go elsewhere before it is where it was going: there may be a wall
func _gives_up() -> float:
	return 0.1


# ---- What they do ----

func _stand_by(creature: Object) -> void:
	if creature.player_distance < TALKING:
		creature.face_player()
	else:
		creature.stand()


func _walk(creature: Object, path: Array) -> void:
	if path.is_empty():
		_stand_by(creature)
		return
	var next: int = _places.get(creature.handle, 0) % path.size()
	if _is_at(creature, path[next]):
		next = (next + 1) % path.size()
	_places[creature.handle] = next
	if _is_at(creature, path[next]) or not _go(creature, path[next]):
		creature.stand()


func _wander(creature: Object, reach: float) -> void:
	var home: Vector3 = _homes.get_or_add(creature.handle, creature.position)
	if not _goals.has(creature.handle) or _is_at(creature, _goals[creature.handle]) or randf() < _gives_up():
		_goals[creature.handle] = home + Vector3(randf_range(-reach, reach), 0, randf_range(-reach, reach))
		creature.stand()
	elif not _go(creature, _goals[creature.handle]):
		creature.stand()


func _follow(creature: Object) -> void:
	var far: float = creature.player_distance
	if far <= FOLLOWS_AT:
		_stand_by(creature)
	elif not (far > RUNS_AFTER and _go_to_player(creature, true)) and not _go_to_player(creature, false):
		creature.stand()


static func _is_at(creature: Object, place: Vector3) -> bool:
	var way: Vector3 = place - creature.position
	return Vector2(way.x, way.z).length() < NEAR
