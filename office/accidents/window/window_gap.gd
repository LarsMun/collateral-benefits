class_name WindowGap
extends Node3D
## Het gat na de klap. Wie uitglijdt en in de buurt komt, gaat er ook door, zo
## vaak als het gebeurt. Verder komt er niemand meer: de plek bij het raam vervalt.

## Zo dichtbij is raak, gezien vanaf het midden van het raam op de vloer.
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
	# Wie hierheen onderweg is, kiest iets anders zodra hij even wordt losgelaten.
	var visitor := spot.occupant
	if is_instance_valid(visitor) and visitor.take_control(self, 10):
		visitor.release_control(self)


## Wie nu uitglijdend bij het raam is, of null. De speler telt niet mee.
func find_slipper() -> Person:
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person == null or person.health.is_dead or not person.is_slipping():
			continue
		var place := _frame.affine_inverse() * person.global_position
		if absf(place.x) < DANGER.x and absf(place.z) < DANGER.y and absf(place.y) < 1.0:
			return person
	return null


## De raamplek die bij dit raam hoort, of null.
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
	# Ook voor de camera en de schrikkers.
	var victims: Array[Node3D] = [person]
	Events.accident_struck.emit(_accident, victims)
