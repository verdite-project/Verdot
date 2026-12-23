## Objects on their way to a place, in all games' scripts: each game's scripts_main.gd moves them on every frame. An object is one of its
## HolylandObject or ZeptarObject: `number`, `here`, `position`, `rotation_degrees`.
extends RefCounted


class Glide:
	signal done
	var object: RefCounted
	var from: Vector3
	var to: Vector3
	var turned_from: Quaternion
	var turned_to: Quaternion
	var turns := false
	var seconds: float
	var gone := 0.0


var _glides := {} # the object's number -> Glide


## `turned`: degrees, or null. One the object is already on ends where it is.
func begin(object: RefCounted, to: Vector3, turned: Variant, seconds: float) -> Signal:
	var glide := Glide.new()
	glide.object = object
	glide.from = object.position
	glide.to = to
	glide.seconds = seconds
	if turned is Vector3:
		glide.turns = true
		glide.turned_from = _turn(object.rotation_degrees)
		glide.turned_to = _turn(turned)
	var before: Glide = _glides.get(object.number)
	_glides[object.number] = glide
	if before != null: # (who waits for it goes on)
		before.done.emit()
	return glide.done


func frame(seconds: float) -> void:
	for number: int in _glides.keys():
		var glide: Glide = _glides.get(number)
		if glide == null: # (forgotten in what another's end began)
			continue
		if not glide.object.here:
			_glides.erase(number)
			continue
		glide.gone += seconds
		var part := clampf(glide.gone / glide.seconds, 0.0, 1.0) if glide.seconds > 0.0 else 1.0
		glide.object.position = glide.from.lerp(glide.to, part)
		if glide.turns:
			var now := Basis(glide.turned_from.slerp(glide.turned_to, part)).get_euler()
			glide.object.rotation_degrees = now * 180.0 / PI
		if part >= 1.0:
			_glides.erase(number)
			glide.done.emit()


func forget() -> void:
	_glides.clear()


static func _turn(degrees: Vector3) -> Quaternion:
	return Quaternion(Basis.from_euler(degrees * PI / 180.0))
