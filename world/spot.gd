class_name Spot
extends Marker3D
## Spot where staff do something. Facing is the -Z axis of the point.

enum Kind { DESK, WINDOW, MEETING, SMOKE, SERVER, GUARD, COPIER, TOILET, COFFEE, LUNCH, CAKE, CLEANING, LIFT, WORKSHOP, WORKSHOP_BREAK }

@export var kind: Kind = Kind.DESK

var occupant: Person


func _ready() -> void:
	add_to_group("spots")


func is_free() -> bool:
	return not is_instance_valid(occupant) or occupant.health.is_dead


func claim(person: Person) -> bool:
	if not is_free() and occupant != person:
		return false
	occupant = person
	return true


func release(person: Person) -> void:
	if occupant == person:
		occupant = null


## Who is really standing or sitting here doing something now, or null. On the way does not count.
func user() -> Person:
	if is_free() or occupant.is_walking or occupant.is_slipping():
		return null
	var offset := occupant.global_position - global_position
	offset.y = 0.0
	return occupant if offset.length() < 0.9 else null


## All spots of one kind.
static func of_kind(tree: SceneTree, wanted: Kind) -> Array[Spot]:
	var result: Array[Spot] = []
	for spot: Spot in tree.get_nodes_in_group("spots"):
		if spot.kind == wanted:
			result.append(spot)
	return result
