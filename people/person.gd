class_name Person
extends CharacterBody3D
## Base for all staff: walking, slipping and dying. Daily routine and
## personality come in subclasses or components.

signal arrived
signal slipped
## Something else controls him now (or null: nobody). See take_control.
signal control_changed(holder: Object)
## He really sits (after sit_down) or stands next to his chair again.
signal sat_down
signal stood_up
## He has been knocked out, or comes round.
signal knocked_out
signal woke_up
## His state changed. See State.
signal state_changed(state: State)

@export var display_name: String = "Employee"
@export var walk_speed: float = 1.6
## Empty: a random appearance.
@export var appearance: Appearance
## Set by whoever puts him on the floor; may be empty.
@export var profile: StaffProfile

const ACCELERATION := 20.0
const TURN_SPEED := 8.0
const ACCIDENT_PRIORITY := 10
## Cause of death when the player finishes someone with his pencil: a murder, not an accident.
const PENCIL_DEATH := &"pencil"
const FRIGHT_PRIORITY := 20
const STAGGER_PRIORITY := 22
const STAGGER_TIME := 0.3
const ARRIVE_DISTANCE := 0.35
const SLIP_SPEED := 5.0
const SLIP_TIME := 0.7
## This is how long it takes to slide onto a chair or get up from it.
const SEAT_TIME := 0.4
## Places to stand next to a chair, seen from the seat. Preferably to the side,
## because behind him is the backrest.
const BESIDE_SEAT: Array[Array] = [
	[Vector3(-0.75, 0, 0.15), Vector3(0.75, 0, 0.15)],
	[Vector3(-0.65, 0, 0.7), Vector3(0.65, 0, 0.7), Vector3(0, 0, 0.95)],
]

## How he is now: one state per person, here and nowhere else. Senses, routine,
## reaction and fighting read it. Later states win: someone who fights and is
## alarmed is fighting, someone unconscious is unconscious whatever he felt.
## What he knows (saw the player, found a body) is not a state; see Watcher.
## FRIGHTENED: an accident nearby, he runs for shelter. ALARMED: busy raising the
## alarm, or listening to an excuse. HUNTING: a guard hunting. FIGHTING: a colleague
## reacting to violence (fleeing, cowering, fighting back).
enum State { CALM, UNEASY, FRIGHTENED, ALARMED, HUNTING, FIGHTING, UNCONSCIOUS, DEAD }
## How wide he sees, in degrees.
const SIGHT_ANGLE := 110.0

enum Slide { NONE, SITTING_DOWN, STANDING_UP, SHIFTING }

## Speed at which something carries him along, like a conveyor belt.
var carried: Vector3
var is_walking: bool = false
var is_seated: bool = false
## Who controls him. Only that one may make him walk, sit or do something.
var controller: Object

## Chance that he takes a blow without being thrown off balance.
var poise: float = 0.0
## Just missed: every blow then lands double.
var is_off_balance: bool = false

## Lies in a cupboard or is gone some other way: nobody sees him any more.
var is_hidden: bool = false

var _out_left: float = 0.0
## His one state. Read it; change it only through feel and calm_down.
var state: State:
	get:
		return _state
var _state := State.CALM
## What each reacting system says he feels; the strongest counts.
var _feelings: Dictionary[Object, State] = {}
var _last_blow: Blow
var _stagger_left: float = 0.0
var _stagger_push: Vector3
## Who gets him back after staggering, see _stagger.
var _resume: Object
var _resume_priority: int = -1
## Separate movement from StaffFightClips that overrides everything, or empty.
var _pose: StringName = &""
var _control_priority: int = -1
var _goal: Vector3
var _slip_left: float = 0.0
var _slip_direction: Vector3
var _activity := CharacterLook.Action.IDLE
var _facing: float = NAN
var _slide := Slide.NONE
var _slide_left: float = 0.0
var _slide_from: Transform3D
var _slide_to: Transform3D
var _seat: Transform3D
## He sits in the chair, even if someone else has already switched is_seated off.
var _in_seat: bool = false
var _seat_action := CharacterLook.Action.SIT
## He walks to his chair.
var _seat_pending: bool = false

@onready var health: Health = $Health
@onready var agent: NavigationAgent3D = $Agent
@onready var look: CharacterLook = $Look


func _ready() -> void:
	health.died.connect(_on_died)
	if profile != null:
		take_strength_of(profile.role)
	if appearance == null:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		appearance = Appearance.random(rng, Appearance.Role.OFFICE)
	look.apply(appearance)
	if look.has_signal(&"settled"):
		look.connect(&"settled", _on_settled)


## Health and footing as his role's data file says.
func take_strength_of(role: StaffRole) -> void:
	health.max_health = role.max_health
	health.current = role.max_health
	poise = role.poise


## Requests control. Higher priority wins: daily routine 0, accident 10, fright 20.
## Whoever loses it notices through control_changed and stops by himself.
func take_control(holder: Object, priority: int) -> bool:
	if health.is_dead:
		return false
	if is_instance_valid(controller) and controller != holder and priority <= _control_priority:
		return false
	_control_priority = priority
	if controller != holder:
		end_pose()
		controller = holder
		control_changed.emit(holder)
	return true


## Gives control back. The daily routine then picks him up again by itself.
func release_control(holder: Object) -> void:
	if controller == holder:
		end_pose()
		controller = null
		_control_priority = -1
		control_changed.emit(null)


## Is fright holding him: a witness, a guard or his own panic? That gives way to the player.
func is_held_by_fright() -> bool:
	return is_instance_valid(controller) and _control_priority == FRIGHT_PRIORITY


## Is he in the middle of an accident? Then everyone leaves him alone.
func is_in_accident() -> bool:
	return is_instance_valid(controller) and _control_priority >= ACCIDENT_PRIORITY \
			and _control_priority < FRIGHT_PRIORITY


## Plays a movement from StaffFightClips until end_pose, or until someone else gets him.
func pose(clip: StringName, speed: float = 1.0) -> void:
	_pose = clip
	StaffFightClips.play(look, clip, speed)


func end_pose() -> void:
	if _pose == &"":
		return
	_pose = &""
	StaffFightClips.finish(look)


## Knocks him out. He holds on to control himself until he comes round.
func knock_out(seconds: float) -> bool:
	if is_unconscious():
		_out_left = maxf(_out_left, seconds)
		return true
	if not take_control(self, 30):
		return false
	end_pose()
	_stagger_left = 0.0
	_out_left = seconds
	_slip_left = 0.0
	stop()
	_slide = Slide.NONE
	is_seated = false
	_in_seat = false
	velocity = Vector3.ZERO
	look.play(CharacterLook.Action.DEAD)
	_update_state()
	knocked_out.emit()
	return true


## A system (witness, guard, fighter, senses) says how he feels because of it.
## Only CALM up to FIGHTING; unconscious and dead he becomes by himself.
func feel(source: Object, feeling: State) -> void:
	assert(feeling <= State.FIGHTING, "unconscious and dead come from the Person itself")
	if feeling == State.CALM:
		_feelings.erase(source)
	else:
		_feelings[source] = feeling
	_update_state()


## The system no longer makes him feel anything.
func calm_down(source: Object) -> void:
	feel(source, State.CALM)


func _update_state() -> void:
	var now := State.CALM
	if health.is_dead:
		now = State.DEAD
	elif is_unconscious():
		now = State.UNCONSCIOUS
	else:
		for source: Object in _feelings.keys():
			if not is_instance_valid(source):
				_feelings.erase(source)
			elif _feelings[source] > now:
				now = _feelings[source]
	if now != _state:
		_state = now
		state_changed.emit(now)


func is_unconscious() -> bool:
	return _out_left > 0.0 and not health.is_dead


## Cannot see, hear or do anything now.
func is_helpless() -> bool:
	return health.is_dead or is_unconscious()


func wake() -> void:
	if not is_unconscious():
		return
	_out_left = 0.0
	is_hidden = false
	_activity = CharacterLook.Action.IDLE
	look.play(CharacterLook.Action.IDLE)
	release_control(self)
	_update_state()
	woke_up.emit()


## Someone hits, stabs or throws. See Blow. Whoever survives staggers briefly;
## then his Fighter decides what he does back.
func receive_blow(blow: Blow) -> Blow.Result:
	if health.is_dead or is_hidden:
		return Blow.Result.IGNORED
	_last_blow = blow
	health.take_damage(blow.damage * (2.0 if is_off_balance else 1.0), blow.kind)
	if not health.is_dead:
		_last_blow = null
		if is_off_balance or randf() >= poise:
			_stagger(blow)
		elif look.has_method(&"flinch"):
			look.call(&"flinch", blow.direction, blow.force / 2.5)
	get_tree().call_group(&"fighters", &"see_blow", self, blow)
	return Blow.Result.HIT


## Death by violence instead of by an accident.
func was_attacked() -> bool:
	return health.is_dead and (_last_blow != null or health.last_cause == Person.PENCIL_DEATH)


func is_staggering() -> bool:
	return _stagger_left > 0.0


## Briefly off balance. Whoever controlled him for an urgent reason (fright, fight)
## gets him back afterwards; the rest start over.
func _stagger(blow: Blow) -> void:
	if is_unconscious() or is_slipping() or is_in_accident():
		return
	if not is_staggering():
		_resume = controller if _control_priority >= FRIGHT_PRIORITY else null
		_resume_priority = _control_priority
	if not take_control(self, STAGGER_PRIORITY):
		return
	is_off_balance = false
	stop()
	_activity = CharacterLook.Action.IDLE
	_leave_seat(global_position)
	_stagger_left = STAGGER_TIME * randf_range(0.85, 1.25)
	_stagger_push = blow.direction * minf(blow.force, 4.0)
	if look.has_method(&"stagger"):
		look.call(&"stagger", blow.direction)
	else:
		_pose = &""
		pose(StaffFightClips.HURT, randf_range(0.9, 1.3))


func _end_stagger() -> void:
	_stagger_left = 0.0
	var next: Object = _resume if is_instance_valid(_resume) else null
	_resume = null
	release_control(self)
	if next != null:
		take_control(next, _resume_priority)


func walk_to(point: Vector3) -> void:
	_goal = point
	agent.target_position = point
	is_walking = true
	_seat_pending = false
	_facing = NAN
	_activity = CharacterLook.Action.IDLE
	_leave_seat(point)


func stop() -> void:
	is_walking = false
	_seat_pending = false


## What he does while standing still, for example talking or drinking. If he sits,
## he gets up for it first, except for SIT and TYPE.
func act(action: CharacterLook.Action) -> void:
	stop()
	if action not in CharacterLook.SEATED:
		_leave_seat(global_position)
	if action in CharacterLook.ONE_SHOTS:
		look.play(action)
	else:
		_activity = action


## Turns calmly to a facing direction (in radians).
func face(angle: float) -> void:
	_facing = angle


## Puts him on a chair directly, for example when loading. The place is on the
## floor, centred under the seat. In the game use sit_down.
func sit_at(place: Transform3D, action := CharacterLook.Action.SIT) -> void:
	stop()
	_slide = Slide.NONE
	is_seated = true
	_in_seat = true
	velocity = Vector3.ZERO
	_seat = place.orthonormalized()
	global_transform = _seat
	reset_physics_interpolation()
	_activity = action


## Walks to the chair and sits down. Then sat_down follows (and no arrived).
func sit_down(place: Transform3D, action := CharacterLook.Action.SIT) -> void:
	var seat := place.orthonormalized()
	_seat_action = action
	if is_seated and _seat.origin.distance_to(seat.origin) < 0.1:
		_activity = action
		return
	var beside := free_place_beside(seat, global_position)
	walk_to(beside)
	_seat = seat
	_seat_pending = true


## Gets up and stands next to the chair. Then stood_up follows.
func stand_up() -> void:
	stop()
	_activity = CharacterLook.Action.IDLE
	_leave_seat(global_position)


## Slides him in SEAT_TIME to a point close by, straight through obstacles.
## Only to free someone who is stuck.
func shift_to(point: Vector3) -> void:
	if not is_seated and _slide == Slide.NONE:
		_start_slide(Slide.SHIFTING, Transform3D(global_basis, point))


## Is he sitting down or getting up?
func is_changing_seat() -> bool:
	return _slide != Slide.NONE


## Free place to stand next to a chair, as close as possible to `toward`.
func free_place_beside(seat: Transform3D, toward: Vector3) -> Vector3:
	for places: Array in BESIDE_SEAT:
		var best := Vector3.INF
		for offset: Vector3 in places:
			var place := seat * offset
			if place.distance_to(toward) < best.distance_to(toward) and _is_free(place, seat.origin):
				best = place
		if best.is_finite():
			return best
	return nearest_walkable(seat.origin)


## Nearest walkable point, at the same height. Without
## (baked) navigation that is the point itself.
func nearest_walkable(point: Vector3) -> Vector3:
	var nearest := NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), point)
	return point if nearest == Vector3.ZERO else Vector3(nearest.x, point.y, nearest.z)


## Who is really standing or sitting at a spot doing something now, or null.
## On the way does not count.
static func using(spot: Spot) -> Person:
	if spot.is_free():
		return null
	var occupant := spot.occupant as Person
	if occupant == null or occupant.is_walking or occupant.is_slipping():
		return null
	var offset := occupant.global_position - spot.global_position
	offset.y = 0.0
	return occupant if offset.length() < 0.9 else null


func is_slipping() -> bool:
	return _slip_left > 0.0


## Slides on in the walking direction. Whatever he hits there is up to the accident.
func slip() -> void:
	if is_helpless() or is_slipping():
		return
	var direction := Vector3(velocity.x, 0.0, velocity.z)
	_slip_direction = direction.normalized() if direction.length() > 0.2 else -global_basis.z
	_slip_left = SLIP_TIME
	var left_seat := is_seated or _slide == Slide.STANDING_UP
	is_seated = false
	_in_seat = false
	_slide = Slide.NONE
	look.play(CharacterLook.Action.SLIP)
	if left_seat:
		stood_up.emit()
	slipped.emit()


func _physics_process(delta: float) -> void:
	if is_unconscious():
		_out_left -= delta
		if _out_left <= 0.0:
			_out_left = 0.01
			wake()
		return
	if _slide != Slide.NONE:
		_do_slide(delta)
		return
	if is_seated:
		if not look.is_busy():
			look.play(_activity)
		return
	var move := Vector3.ZERO
	if is_staggering():
		_stagger_left -= delta
		move = _stagger_push * clampf(_stagger_left / STAGGER_TIME, 0.0, 1.0)
		if _stagger_left <= 0.0:
			_end_stagger()
	elif is_slipping():
		_slip_left -= delta
		move = _slip_direction * SLIP_SPEED
	elif is_walking and not look.is_busy(): # first upright, then walk again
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
	if _pose != &"" or look.is_busy():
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
		if _seat_pending:
			_seat_pending = false
			_activity = _seat_action
			_start_slide(Slide.SITTING_DOWN, _seat)
		else:
			arrived.emit()
		return Vector3.ZERO
	var next := agent.get_next_path_position()
	# The last bit goes straight, so that he ends up exactly there.
	var direction := offset if agent.is_navigation_finished() else next - global_position
	direction.y = 0.0
	if direction.length() < 0.01:
		if not NavigationServer3D.map_get_regions(agent.get_navigation_map()).is_empty():
			return Vector3.ZERO
		direction = offset # room without navigation: straight ahead
	direction = direction.normalized()
	rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), TURN_SPEED * delta)
	return direction


func _leave_seat(toward: Vector3) -> void:
	# Whoever is startled is already standing according to is_seated, but still has to get out of the chair.
	var stuck_in_seat := _in_seat and global_position.distance_to(_seat.origin) < 0.3
	if not is_seated and not stuck_in_seat and _slide != Slide.SITTING_DOWN:
		return
	if _slide == Slide.STANDING_UP:
		return
	is_seated = false
	_in_seat = false
	var place := free_place_beside(_seat, toward)
	_start_slide(Slide.STANDING_UP, Transform3D(global_basis, place))


func _start_slide(kind: Slide, target: Transform3D) -> void:
	_slide = kind
	_slide_left = SEAT_TIME
	_slide_from = global_transform.orthonormalized()
	_slide_to = target
	velocity = Vector3.ZERO


func _do_slide(delta: float) -> void:
	_slide_left -= delta
	var progress := smoothstep(0.0, 1.0, 1.0 - _slide_left / SEAT_TIME)
	global_transform = _slide_from.interpolate_with(_slide_to, progress)
	if not look.is_busy():
		look.play(_activity)
	if _slide_left > 0.0:
		return
	var finished := _slide
	_slide = Slide.NONE
	if finished == Slide.SITTING_DOWN:
		is_seated = true
		_in_seat = true
		sat_down.emit()
	elif finished == Slide.STANDING_UP:
		stood_up.emit()


## Can someone stand here, and can he get there from the chair?
func _is_free(place: Vector3, from: Vector3) -> bool:
	for other: Node3D in get_tree().get_nodes_in_group("people"):
		if other != self and other.global_position.distance_to(place) < 0.6:
			return false
	if nearest_walkable(place).distance_to(place) > 0.25:
		return false
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP, place + Vector3.UP, collision_mask)
	if not space.intersect_ray(ray).is_empty():
		return false
	var body := CylinderShape3D.new()
	body.radius = 0.3
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = place + Vector3.UP * 0.9
	query.collision_mask = collision_mask
	return space.intersect_shape(query, 1).is_empty()


func _on_died() -> void:
	is_walking = false
	_pose = &""
	_stagger_left = 0.0
	set_physics_process(false)
	collision_layer = 0
	if _last_blow != null and _last_blow.kind == health.last_cause:
		look.go_limp(_last_blow.direction * _last_blow.force, _last_blow.point)
	else:
		look.play(CharacterLook.Action.DEAD)
	_update_state()
	PeopleEvents.person_died.emit(self, health.last_cause)


## The body has finished rolling: the Person moves along to where it lies.
func _on_settled(place: Vector3, angle: float) -> void:
	if not is_helpless():
		return
	global_position = Vector3(place.x, global_position.y, place.z)
	rotation.y = angle
	reset_physics_interpolation()
