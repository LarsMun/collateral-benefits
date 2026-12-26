class_name Gun
extends Marker3D
## Schiet met een WeaponData. Staat op de plek van de loop; speler en vijanden
## gebruiken allebei dit component.

const BULLET_SCENE := preload("res://weapons/bullet.tscn")

@export var weapon: WeaponData

var _cooldown: float = 0.0


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


## Schiet in de kijkrichting van de schutter, als het wapen er klaar voor is.
func try_fire(shooter: CollisionObject3D) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = 1.0 / weapon.shots_per_second
	var bullet: Bullet = BULLET_SCENE.instantiate()
	bullet.weapon = weapon
	bullet.shooter = shooter
	# Start in het midden van de schutter, zodat je niet door een muur schiet
	# als de loop erin steekt.
	var origin := shooter.global_position
	bullet.position = Vector3(origin.x, global_position.y, origin.z)
	var spread := deg_to_rad(weapon.spread_degrees)
	bullet.rotation.y = shooter.global_rotation.y + randf_range(-spread, spread)
	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()
