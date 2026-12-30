class_name WindowGap
extends Node3D
## The hole after the blow. Whoever slips and comes near goes through it too, as
## often as it happens. Nobody else comes any more: the spot at the window is dropped.

## This close is a hit, seen from the middle of the window on the floor.
const DANGER := Vector2(1.15, 1.2)
const SPOT_DISTANCE := 1.6

var is_open: bool = false

var _frame: Transform3D
var _accident: Accident


func prepare(accident: Accident, frame: Transform3D) -> void:
	_accident = accident
	_frame = frame


func open() -> void:
	is_open = true
	var spot := nearest_spot(get_tree(), _frame.origin)
	if spot == null:
		return
	spot.remove_from_group("spots")
	# Whoever is on the way here picks something else as soon as he is let go for a moment.
	var visitor := spot.occupant as Person if is_instance_valid(spot.occupant) else null
	if visitor != null and visitor.take_control(self, 10):
		visitor.release_control(self)


## Who is slipping by the window right now, or null. The player does not count.
func find_slipper() -> Person:
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person == null or person.health.is_dead or not person.is_slipping():
			continue
		var place := _frame.affine_inverse() * person.global_position
		if absf(place.x) < DANGER.x and absf(place.z) < DANGER.y and absf(place.y) < 1.0:
			return person
	return null


## The window spot belonging to this window, or null.
static func nearest_spot(tree: SceneTree, window: Vector3) -> Spot:
	var best: Spot = null
	var nearest := SPOT_DISTANCE
	for spot in Spot.of_kind(tree, Spot.Kind.WINDOW):
		var distance := spot.global_position.distance_to(window)
		if distance < nearest:
			nearest = distance
			best = spot
	return best


func _physics_process(_delta: float) -> void:
	if not is_open:
		return
	var person := find_slipper()
	if person:
		_swallow(person)


func _swallow(person: Person) -> void:
	person.take_control(self, 10)
	WindowFall.start(self, person, _frame, false, false)
	Sfx.play(self, &"slam", person.global_position, -8.0, 1.3)
	person.health.take_damage(INF, _accident.cause)
	# Also for the camera and the people who get a fright.
	var victims: Array[Node3D] = [person]
	Events.accident_struck.emit(_accident, victims)
