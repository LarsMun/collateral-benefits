class_name Stain
extends Node3D
## Een spoor: bloed dat iemand kan vinden. Groep "stains".
## Bloed van een ongeval is niet verdacht, bloed van een aanval wel.

const MAX_STAINS := 40
const MAX_SIZE := 1.3

## Ruwe straal in meters; bepaalt hoe snel het opvalt.
var size: float = 0.5
var is_suspicious: bool = true
## Genoeg bloed om in te stappen; een voetafdruk is dat nooit.
var is_wet: bool = true


static func add(parent: Node, at: Vector3, radius: float, suspicious: bool = true) -> Stain:
	var stain := Stain.new()
	stain.size = radius
	stain.is_suspicious = suspicious
	stain.position = at
	stain.add_to_group("stains")
	parent.add_child(stain)
	return stain


## Als add, maar voegt samen met een spoor dat er al ligt en houdt het aantal
## beperkt: het kleinste spoor maakt plaats. `at` is ten opzichte van `parent`.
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
