class_name Person
extends CharacterBody3D
## Basis voor al het personeel: lopen, uitglijden en doodgaan. Dagritme en
## persoonlijkheid komen in subklassen of componenten.

signal arrived
signal slipped

@export var display_name: String = "Medewerker"
@export var walk_speed: float = 1.6
## Leeg: een willekeurig uiterlijk.
@export var appearance: Appearance

const ACCELERATION := 20.0
const TURN_SPEED := 8.0
const ARRIVE_DISTANCE := 0.35
const SLIP_SPEED := 5.0
const SLIP_TIME := 0.7

## Snelheid waarmee iets hem meeneemt, zoals een lopende band.
var carried: Vector3
var is_walking: bool = false
var is_seated: bool = false

var _goal: Vector3
var _slip_left: float = 0.0
var _slip_direction: Vector3
var _activity := CharacterLook.Action.IDLE
var _facing: float = NAN

@onready var health: Health = $Health
@onready var agent: NavigationAgent3D = $Agent
@onready var look: CharacterLook = $Look


func _ready() -> void:
	health.died.connect(_on_died)
	if appearance == null:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		appearance = Appearance.random(rng, Appearance.Role.OFFICE)
	look.apply(appearance)


func walk_to(point: Vector3) -> void:
	_goal = point
	agent.target_position = point
	is_walking = true
	is_seated = false
	_facing = NAN
	_activity = CharacterLook.Action.IDLE


func stop() -> void:
	is_walking = false


## Wat hij doet als hij stilstaat, bijvoorbeeld praten of drinken.
func act(action: CharacterLook.Action) -> void:
	is_walking = false
	if action in CharacterLook.ONE_SHOTS:
		look.play(action)
	else:
		_activity = action


## Draait rustig naar een kijkrichting (in radialen).
func face(angle: float) -> void:
	_facing = angle


## Gaat op een stoel zitten. De plek ligt op de vloer, midden onder de zitting.
func sit_at(place: Transform3D, action := CharacterLook.Action.SIT) -> void:
	is_walking = false
	is_seated = true
	velocity = Vector3.ZERO
	global_transform = place
	reset_physics_interpolation()
	_activity = action


func is_slipping() -> bool:
	return _slip_left > 0.0


## Glijdt door in de looprichting. Wat hij daar raakt, is aan het ongeval.
func slip() -> void:
	if health.is_dead or is_slipping():
		return
	var direction := Vector3(velocity.x, 0.0, velocity.z)
	_slip_direction = direction.normalized() if direction.length() > 0.2 else -global_basis.z
	_slip_left = SLIP_TIME
	is_seated = false
	look.play(CharacterLook.Action.SLIP)
	slipped.emit()


func _physics_process(delta: float) -> void:
	if is_seated:
		look.play(_activity)
		return
	var move := Vector3.ZERO
	if is_slipping():
		_slip_left -= delta
		move = _slip_direction * SLIP_SPEED
	elif is_walking and not look.is_busy(): # eerst overeind, dan weer lopen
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
	if not is_walking and not is_nan(_facing):
		rotation.y = rotate_toward(rotation.y, _facing, TURN_SPEED * 0.5 * delta)
	_animate(flat.length())


func _animate(pace: float) -> void:
	if look.is_busy():
		return
	if pace > 2.4:
		look.play(CharacterLook.Action.RUN, pace / CharacterLook.RUN_PACE)
	elif pace > 0.2:
		look.play(CharacterLook.Action.WALK, pace / CharacterLook.WALK_PACE)
	else:
		look.play(_activity)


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
	look.play(CharacterLook.Action.DEAD)
	Events.person_died.emit(self, health.last_cause)
