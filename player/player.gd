class_name Player
extends CharacterBody3D

signal keys_changed

@export var speed: float = 6.0
@export var acceleration: float = 60.0

## Snelheid waarmee iets hem meeneemt, zoals een lopende band.
var carried: Vector3
var keys: Array[Keycard.Type] = []

@onready var health: Health = $Health
@onready var gun: Gun = $Gun


func _physics_process(delta: float) -> void:
	_move(delta)
	_aim()
	# Met beperkte munitie telt elke klik, anders kun je blijven schieten.
	var limited := gun.ammo >= 0
	if Input.is_action_just_pressed("fire") if limited else Input.is_action_pressed("fire"):
		gun.try_fire(self)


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
	velocity += carried
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	carried = Vector3.ZERO


func _aim() -> void:
	# Snijpunt van de muis met een horizontaal vlak op schiethoogte.
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var plane := Plane(Vector3.UP, gun.global_position.y)
	var target: Variant = plane.intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if target == null:
		return
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0
	if to_target.length() > 0.3:
		rotation.y = atan2(-to_target.x, -to_target.z)


func add_key(key: Keycard.Type) -> void:
	if not has_key(key):
		keys.append(key)
		keys_changed.emit()


func has_key(key: Keycard.Type) -> bool:
	return key in keys
