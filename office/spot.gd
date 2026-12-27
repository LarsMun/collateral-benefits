class_name Spot
extends Marker3D
## Plek waar personeel iets doet. Kijkrichting is de -Z-as van het punt.

enum Kind { DESK, WINDOW, MEETING, SMOKE, SERVER, GUARD, COPIER, TOILET, COFFEE, LUNCH, CAKE, CLEANING, LIFT }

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


## Alle plekken van een soort.
static func of_kind(tree: SceneTree, wanted: Kind) -> Array[Spot]:
	var result: Array[Spot] = []
	for spot: Spot in tree.get_nodes_in_group("spots"):
		if spot.kind == wanted:
			result.append(spot)
	return result
