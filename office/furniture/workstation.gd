@tool
class_name Workstation
extends Node3D
## Complete werkplek: bureau, stoel, computer en rommel. Elke seed geeft een eigen,
## vaste kleine afwijking, zodat een rij bureaus niet gekloond oogt.

enum Clutter { NETJES, CHAOS, PERSOONLIJK, GEEN }

const CLUTTER_SCENES: Array[PackedScene] = [
	preload("res://office/furniture/desk_clutter_a.tscn"),
	preload("res://office/furniture/desk_clutter_b.tscn"),
	preload("res://office/furniture/desk_clutter_c.tscn"),
]
const DESK_HEIGHT := 0.74
const CHAIR_PLACE := Vector3(0, 0, 1.05)

@export_enum("Netjes", "Chaos", "Persoonlijk", "Geen") var clutter: int = Clutter.NETJES:
	set(value):
		clutter = value
		_arrange()

## Zelfde seed, zelfde opstelling.
@warning_ignore("shadowed_global_identifier")
@export var seed: int = 0:
	set(value):
		seed = value
		_arrange()

var _clutter_node: Node3D


func _ready() -> void:
	add_to_group("workstations")
	_arrange()


## Schuift de stoel recht aan voor iemand die gaat zitten. Geeft de plek terug
## waar hij zit, met de kijkrichting naar het scherm.
func occupy() -> Transform3D:
	var chair: Node3D = $Chair
	var place := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.74))
	if is_inside_tree() and not chair.transform.is_equal_approx(place):
		create_tween().tween_property(chair, "transform", place, 0.35)
	return global_transform * place


func _arrange() -> void:
	if not is_node_ready():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed)
	var chair: Node3D = $Chair
	chair.position = CHAIR_PLACE + Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.03, 0.03))
	chair.rotation.y = deg_to_rad(rng.randf_range(-22, 22))
	var computer: Node3D = $Computer
	computer.position = Vector3(rng.randf_range(-0.015, 0.015), DESK_HEIGHT, rng.randf_range(-0.01, 0.01))
	computer.rotation.y = deg_to_rad(rng.randf_range(-3, 3))

	if _clutter_node:
		remove_child(_clutter_node)
		_clutter_node.queue_free()
		_clutter_node = null
	if clutter < 0 or clutter >= CLUTTER_SCENES.size():
		return
	_clutter_node = CLUTTER_SCENES[clutter].instantiate()
	_clutter_node.position.y = DESK_HEIGHT
	add_child(_clutter_node)
	# Wat aan het paneel hangt blijft recht; alleen wat los ligt verschuift.
	var loose: Node3D = _clutter_node.get_node("Loose")
	loose.position = Vector3(rng.randf_range(-0.012, 0.012), 0, rng.randf_range(-0.008, 0.012))
	loose.rotation.y = deg_to_rad(rng.randf_range(-1.5, 1.5))
