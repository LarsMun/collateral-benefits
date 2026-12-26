class_name Player
extends CharacterBody3D

const BULLET_SCENE := preload("res://weapons/bullet.tscn")

@export var speed: float = 6.0
@export var acceleration: float = 60.0
@export var weapon: WeaponData

var _cooldown: float = 0.0

@onready var health: Health = $Health
@onready var muzzle: Marker3D = $Muzzle


func _physics_process(delta: float) -> void:
	_move(delta)
	_aim()
	_cooldown = maxf(_cooldown - delta, 0.0)
	if Input.is_action_pressed("fire") and _cooldown == 0.0:
		_shoot()


func _move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Draai de invoer mee met de camera, zodat W altijd "omhoog op het scherm" is.
	var yaw := get_viewport().get_camera_3d().global_rotation.y
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(direction * speed, acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func _aim() -> void:
	# Snijpunt van de muis met een horizontaal vlak op schiethoogte.
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var plane := Plane(Vector3.UP, muzzle.global_position.y)
	var target: Variant = plane.intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if target == null:
		return
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0
	if to_target.length() > 0.3:
		rotation.y = atan2(-to_target.x, -to_target.z)


func _shoot() -> void:
	_cooldown = 1.0 / weapon.shots_per_second
	var bullet: Bullet = BULLET_SCENE.instantiate()
	bullet.weapon = weapon
	bullet.shooter = self
	# Start in het midden van de speler, zodat je niet door een muur schiet
	# als de loop erin steekt.
	bullet.position = Vector3(global_position.x, muzzle.global_position.y, global_position.z)
	var spread := deg_to_rad(weapon.spread_degrees)
	bullet.rotation.y = rotation.y + randf_range(-spread, spread)
	get_tree().current_scene.add_child(bullet)
	bullet.reset_physics_interpolation()
