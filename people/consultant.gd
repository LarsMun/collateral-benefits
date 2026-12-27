class_name Consultant
extends CharacterBody3D
## De speler: een onopvallend mannetje met een klembord en een potlood.

@export var speed: float = 3.6
@export var acceleration: float = 40.0

const TURN_SPEED := 12.0

## Snelheid waarmee iets hem meeneemt, zoals een lopende band.
var carried: Vector3

@onready var health: Health = $Health
@onready var look: CharacterLook = $Look


func _ready() -> void:
	look.apply(Appearance.consultant())
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Draai de invoer mee met de camera, zodat W altijd "omhoog op het scherm" is.
	var yaw := get_viewport().get_camera_3d().global_rotation.y
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(direction * speed, acceleration * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if not is_on_floor():
		velocity += get_gravity() * delta
	velocity += carried
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	carried = Vector3.ZERO

	if direction.length() > 0.1:
		var angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, angle, 1.0 - exp(-TURN_SPEED * delta))
	_animate(flat.length())


func _animate(pace: float) -> void:
	if look.is_busy():
		return
	if pace > 2.4:
		look.play(CharacterLook.Action.RUN, pace / CharacterLook.RUN_PACE)
	elif pace > 0.2:
		look.play(CharacterLook.Action.WALK, pace / CharacterLook.WALK_PACE)
	else:
		look.play(CharacterLook.Action.IDLE)


func _on_died() -> void:
	set_physics_process(false)
	collision_layer = 0
	look.play(CharacterLook.Action.DEAD)
