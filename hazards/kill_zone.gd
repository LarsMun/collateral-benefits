extends Area3D
## Dodelijk gebied, bijvoorbeeld de bodem van een put.

@export var cause: StringName = &"fall"


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		var health := Health.of(body)
		if health and not health.is_dead:
			health.take_damage(INF, cause)
			Sfx.play(self, &"slam", body.global_position, -4.0, 1.5)
			Gore.chunks(get_tree().current_scene, body.global_position + Vector3.UP * 0.5, 8)
			get_tree().call_group("camera_rig", "shake", 0.15)
			get_tree().call_group("camera_rig", "watch", body.global_position, 2.0)
