class_name Consultant
extends PlayerBody
## The player: an inconspicuous little man with a clipboard and a pencil.

## Ordinary walking pace. With `hurry` (Shift) he walks briskly; he does not run.
@export var speed: float = 1.8
@export var acceleration: float = 12.0

const HURRY := 1.65
const TURN_SPEED := 9.0

## Speed at which something carries him along, like a conveyor belt.
var carried: Vector3
## True while the player holds a movement key.
var is_steering: bool = false

## The blow he felt last.
var last_blow: Blow

var _is_caught: bool = false
## Movement from PeopleClips that is playing now, or empty.
var _clip: StringName = &""

@onready var health: Health = $Health
@onready var look: CharacterLook = $Look
@onready var pencil: Pencil = $Pencil
@onready var notebook: Notebook = $Notebook
## Whom he is dragging behind him.
@onready var grip: BodyGrip = $Grip
@onready var fight: Fight = $Fight
@onready var fitness: Fitness = $Fitness
@onready var _call_out: CallOut = $CallOut


func _ready() -> void:
	look.apply(Appearance.consultant())
	health.died.connect(_on_died)
	PeopleEvents.player_caught.connect(_on_caught)


## False if he is dead or arrested: then he does nothing any more.
func is_active() -> bool:
	return not health.is_dead and not _is_caught


func shows_blade() -> bool:
	return fight.shows_blade()


func take_weapon(item: ThrownItem) -> void:
	fight.take_weapon(item)


func land_item(item: ThrownItem, victim: Person, at: Vector3) -> void:
	fight.land_item(item, victim, at)


func _physics_process(delta: float) -> void:
	var direction := steering()
	is_steering = direction.length() > 0.1

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = fight.motion(flat, direction * speed * _pace(direction), delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if not is_on_floor():
		velocity += get_gravity() * delta
	velocity += carried
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	carried = Vector3.ZERO

	var aimed := fight.facing()
	if aimed != Vector3.ZERO:
		_turn_to(aimed, delta, Fight.TURN_SPEED)
	elif fight.holds_facing():
		pass
	elif is_steering:
		_turn_to(direction, delta)
	elif pencil.is_working():
		_turn_to(pencil.focus - global_position, delta)
	_animate(flat.length())


## Whoever drags walks slowly and cannot walk briskly.
func _pace(direction: Vector3) -> float:
	if grip.is_dragging():
		return grip.pace_toward(direction)
	return HURRY if Input.is_action_pressed("hurry") else 1.0


## What the player asks with the movement keys, seen from the camera.
func steering() -> Vector3:
	if _is_caught:
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Rotate the input with the camera, so that W is always "up on the screen".
	var camera := get_viewport().get_camera_3d()
	var yaw := camera.global_rotation.y if camera != null else 0.0
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)


func _turn_to(direction: Vector3, delta: float, turn_speed: float = TURN_SPEED) -> void:
	if Vector2(direction.x, direction.z).length() > 0.05:
		var angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, angle, 1.0 - exp(-turn_speed * delta))


func _animate(pace: float) -> void:
	if fight.animate(pace):
		_clip = &""
		return
	if _animate_with_people(pace):
		return
	if pencil.is_working():
		if not look.is_busy():
			look.play(CharacterLook.Action.INTERACT)
		return
	# If he breaks off, the movement does not continue: INTERACT belongs to the work.
	if look.is_busy() and look.action != CharacterLook.Action.INTERACT:
		return
	if pace > 2.1:
		look.play(CharacterLook.Action.HURRY, pace / CharacterLook.HURRY_PACE)
	elif pace > 0.2:
		look.play(CharacterLook.Action.WALK, pace / CharacterLook.WALK_PACE)
	else:
		look.play(CharacterLook.Action.IDLE)


## Movements for what he does with people. False: just walking or standing.
func _animate_with_people(pace: float) -> bool:
	var work := pencil.current as PersonSabotage
	if work != null and work.clip != &"":
		_clip = work.clip
		PeopleClips.play(look, _clip)
		return true
	if grip.is_dragging() and not pencil.is_working():
		var walks := pace > 0.15
		_clip = PeopleClips.HAUL if walks else PeopleClips.HAUL_REST
		PeopleClips.play(look, _clip, 0.2, maxf(pace / CharacterLook.WALK_PACE, 0.6) if walks else 1.0)
		return true
	if _clip == &"":
		return false
	# A blow or scribble may play out if he is hit and stays standing.
	if _clip in [PeopleClips.BONK, PeopleClips.REVIEW] and pencil.has_just_finished() and not is_steering:
		return true
	_clip = &""
	PeopleClips.finish(look)
	return false


func _on_died() -> void:
	_drop_everything()
	set_physics_process(false)
	collision_layer = 0
	if last_blow != null and last_blow.kind == health.last_cause:
		look.go_limp(last_blow.direction * last_blow.force, last_blow.point)
	else:
		look.play(CharacterLook.Action.DEAD)


## Someone hits or throws. See Blow.
func receive_blow(blow: Blow) -> Blow.Result:
	if not is_active() or is_untouchable:
		return Blow.Result.IGNORED
	return fight.receive(blow)


## The round is over: he does nothing any more.
func finish() -> void:
	_on_caught(null)


func _on_caught(_guard: Person) -> void:
	if is_active():
		_drop_everything()
		_is_caught = true


func _drop_everything() -> void:
	fight.cancel()
	pencil.cancel()
	grip.let_go()
	_clip = &""
	_call_out.let_go()
	get_tree().call_group("clipboard", "close")
