class_name Shredder
extends Node3D
## Versnipperaar. Wie bij de rollen komt, gaat erdoor.

const CAUSE := &"shredder"

## Zo lang spuiten de resten eruit.
@export var spray_time: float = 1.6

var _spray_left: float = 0.0
var _next_burst: float = 0.0

@onready var _rollers: Array[Node3D] = [$RollerLow, $RollerHigh]
@onready var _blood: Node3D = $Blood
@onready var _mouth: Area3D = $Mouth


func _physics_process(delta: float) -> void:
	for body in _mouth.get_overlapping_bodies():
		var health := Health.of(body)
		if health and not health.is_dead:
			_shred(health)

	if _spray_left > 0.0:
		_spray_left -= delta
		_next_burst -= delta
		if _next_burst <= 0.0:
			_next_burst = 0.09
			Gore.chunks(get_tree().current_scene, to_global(Vector3(0.0, 1.9, 0.0)), 2)


func _process(delta: float) -> void:
	var pace := 16.0 if _spray_left > 0.0 else 6.0
	_rollers[0].rotate_object_local(Vector3.UP, pace * delta)
	_rollers[1].rotate_object_local(Vector3.UP, -pace * delta)


func _shred(health: Health) -> void:
	health.take_damage(INF, CAUSE)
	_blood.visible = true
	_spray_left = spray_time
	var level := get_tree().current_scene
	Gore.pool(level, Vector3(global_position.x, 0.02, global_position.z) + global_basis.z * 1.6, 1.1, 24)
	Sfx.play(self, &"grind", global_position, 4.0)
	Sfx.play(self, &"squish", global_position, 2.0, 0.8)
	get_tree().call_group("camera_rig", "shake", 0.2)
	get_tree().call_group("camera_rig", "watch", global_position, 3.0)
