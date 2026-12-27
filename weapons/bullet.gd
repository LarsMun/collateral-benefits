class_name Bullet
extends Node3D
## Vliegt langs zijn eigen -Z-as. Gebruikt per physics-stap een raycast, zodat
## snelle kogels niet door dunne objecten heen schieten.

@export_flags_3d_physics var hit_mask: int = 15 # world, player, props, enemies

var weapon: WeaponData
var shooter: CollisionObject3D

var _travelled: float = 0.0


func _physics_process(delta: float) -> void:
	var step := weapon.bullet_speed * delta
	var from := global_position
	var to := from - global_basis.z * step

	var query := PhysicsRayQueryParameters3D.create(from, to, hit_mask)
	if is_instance_valid(shooter):
		query.exclude = [shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	if hit:
		var health := Health.of(hit.collider)
		if health:
			health.take_damage(weapon.damage, &"bullet")
		if weapon.noise_radius > 0.0:
			get_tree().call_group("guards", "hear_noise", hit.position, weapon.noise_radius)
		queue_free()
		return

	global_position = to
	_travelled += step
	if _travelled >= weapon.max_range:
		queue_free()
