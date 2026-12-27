class_name Person
extends CharacterBody3D
## Basis voor al het personeel: lopen, uitglijden en doodgaan. Dagritme en
## persoonlijkheid komen in subklassen of componenten.

signal arrived
signal slipped

@export var display_name: String = "Medewerker"
@export var walk_speed: float = 2.2

const ACCELERATION := 20.0
const TURN_SPEED := 8.0
const ARRIVE_DISTANCE := 0.35
const SLIP_SPEED := 5.0
const SLIP_TIME := 0.7

## Snelheid waarmee iets hem meeneemt, zoals een lopende band.
var carried: Vector3
var is_walking: bool = false

var _goal: Vector3
var _slip_left: float = 0.0
var _slip_direction: Vector3

@onready var health: Health = $Health
@onready var agent: NavigationAgent3D = $Agent


func _ready() -> void:
	health.died.connect(_on_died)


func walk_to(point: Vector3) -> void:
	_goal = point
	agent.target_position = point
	is_walking = true


func stop() -> void:
	is_walking = false


func is_slipping() -> bool:
	return _slip_left > 0.0


## Glijdt door in de looprichting. Wat hij daar raakt, is aan het ongeval.
func slip() -> void:
	if health.is_dead or is_slipping():
		return
	var direction := Vector3(velocity.x, 0.0, velocity.z)
	_slip_direction = direction.normalized() if direction.length() > 0.2 else -global_basis.z
	_slip_left = SLIP_TIME
	slipped.emit()


func _physics_process(delta: float) -> void:
	var move := Vector3.ZERO
	if is_slipping():
		_slip_left -= delta
		move = _slip_direction * SLIP_SPEED
	elif is_walking:
		move = _next_step(delta) * walk_speed

	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(move, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if not is_on_floor():
		velocity += get_gravity() * delta
	velocity += carried
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	carried = Vector3.ZERO


func _next_step(delta: float) -> Vector3:
	var offset := _goal - global_position
	offset.y = 0.0
	if offset.length() < ARRIVE_DISTANCE:
		is_walking = false
		arrived.emit()
		return Vector3.ZERO
	var next := agent.get_next_path_position()
	# Het laatste stukje gaat rechtstreeks, zodat hij precies uitkomt.
	var direction := offset if agent.is_navigation_finished() else next - global_position
	direction.y = 0.0
	if direction.length() < 0.01:
		return Vector3.ZERO
	direction = direction.normalized()
	rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), TURN_SPEED * delta)
	return direction


func _on_died() -> void:
	is_walking = false
	set_physics_process(false)
	collision_layer = 0
	$Body.rotation.x = PI / 2.0
	$Body.position.y = 0.35
	Events.person_died.emit(self, health.last_cause)
