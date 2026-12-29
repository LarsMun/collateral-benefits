class_name BloodTrail
extends Node
## Whoever is wounded leaves drops behind: every half metre while walking, now and
## then on the same spot while standing still. See Gore.trail.

var amount: float = 1.0
var seconds: float = 0.0

var _last: Vector3
var _next: float = 0.3
var _wait: float = 1.0

@onready var _walker: Node3D = get_parent()


func _ready() -> void:
	_last = _walker.global_position


func stop() -> void:
	queue_free()


func _physics_process(delta: float) -> void:
	seconds -= delta
	var health := Health.of(_walker)
	if seconds <= 0.0 or (health != null and health.is_dead):
		stop()
		return
	_wait -= delta
	var place := _walker.global_position
	if place.distance_to(_last) < _next and _wait > 0.0:
		return
	_last = place
	_next = randf_range(0.25, 0.75) / maxf(amount, 0.3)
	_wait = randf_range(1.2, 3.0) / maxf(amount, 0.3)
	var side := Vector3(randf_range(-0.12, 0.12), 0.0, randf_range(-0.12, 0.12))
	for i in randi_range(1, 2):
		BloodLayer.of(_walker).drip(place + side + Vector3.UP * randf_range(0.7, 1.0), side * 2.0, randf_range(0.011, 0.02))
