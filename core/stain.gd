class_name Stain
extends Node3D
## A trace: blood that someone can find. Group "stains".
## Blood from an accident is not suspicious, blood from an attack is.

const MAX_STAINS := 40
const MAX_SIZE := 1.3

## Rough radius in metres; determines how quickly it is noticed.
var size: float = 0.5
var is_suspicious: bool = true
## Enough blood to step in; a footprint never is.
var is_wet: bool = true


static func add(parent: Node, at: Vector3, radius: float, suspicious: bool = true) -> Stain:
	var stain := Stain.new()
	stain.size = radius
	stain.is_suspicious = suspicious
	stain.position = at
	stain.add_to_group("stains")
	parent.add_child(stain)
	return stain


## Like add, but merges with a trace that is already there and keeps the number
## limited: the smallest trace makes way. `at` is relative to `parent`.
static func leave(parent: Node, at: Vector3, radius: float, suspicious: bool = true, wet: bool = true) -> Stain:
	var place := (parent as Node3D).global_transform * at if parent is Node3D else at
	var smallest: Stain = null
	var count := 0
	for node in parent.get_tree().get_nodes_in_group("stains"):
		var stain := node as Stain
		if stain == null or stain.is_queued_for_deletion():
			continue
		count += 1
		if smallest == null or stain.size < smallest.size:
			smallest = stain
		if stain.is_suspicious == suspicious and stain.is_wet == wet \
				and stain.global_position.distance_to(place) < maxf(stain.size, 0.6):
			stain.size = minf(sqrt(stain.size * stain.size + radius * radius), maxf(MAX_SIZE, radius))
			return stain
	if count >= MAX_STAINS:
		smallest.queue_free()
	var result := add(parent, at, radius, suspicious)
	result.is_wet = wet
	return result
