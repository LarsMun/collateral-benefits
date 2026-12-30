class_name Spot
extends Marker3D
## Spot where staff do something. Facing is the -Z axis of the point.

enum Kind { DESK, WINDOW, MEETING, SMOKE, SERVER, GUARD, COPIER, TOILET, COFFEE, LUNCH, CAKE, CLEANING, LIFT, WORKSHOP, WORKSHOP_BREAK }

@export var kind: Kind = Kind.DESK
## Own stay for an outing here, in seconds; goes before that of the errand.
## Longest 0: as the errand says.
@export var min_seconds: float = 0.0
@export var max_seconds: float = 0.0

## Who claimed it, a Person; places come before people, so only a body here.
## Who is really busy here: Person.using(spot).
var occupant: Node3D
## Out of order (a fault is open): staff do not come here for an outing.
## It can still be claimed, for instance by whoever repairs it.
var out_of_order: bool = false


func _ready() -> void:
	add_to_group("spots")


func is_free() -> bool:
	return not is_instance_valid(occupant) or Health.of(occupant).is_dead


func claim(person: Node3D) -> bool:
	if not is_free() and occupant != person:
		return false
	occupant = person
	return true


func release(person: Node3D) -> void:
	if occupant == person:
		occupant = null


## All spots of one kind.
static func of_kind(tree: SceneTree, wanted: Kind) -> Array[Spot]:
	var result: Array[Spot] = []
	for spot: Spot in tree.get_nodes_in_group("spots"):
		if spot.kind == wanted:
			result.append(spot)
	return result
