class_name KnockOut
extends PersonSabotage
## Knocking someone out from behind with the clipboard.

const SECONDS := 75.0
const DISTANCE := 1.15
## Half angle behind his back, and how wide it is when the blow is already on its way.
const HALF_ANGLE := 50.0
const SWING_ANGLE := 75.0
## This long the player really has to sneak up on him. Whoever walks past sees nothing.
const SNEAK_TIME := 0.25
const STILL := 0.3
## Priority of an accident that already has him: the player stays out of that.
const ACCIDENT_PRIORITY := 10

var _sneaked: float = 0.0


func _init() -> void:
	label = "ACTION_KNOCK_OUT"
	work_time = 0.4
	clip = PeopleClips.BONK
	while_moving = true
	position = Vector3(0, 1.5, 0.1)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	if player != null and _is_sneaking(player):
		_sneaked += delta
	else:
		_sneaked = 0.0


func can_perform() -> bool:
	if person.is_helpless() or person.is_hidden or person.is_seated or person.is_changing_seat() \
			or person.is_slipping():
		return false
	var watcher := Watcher.of(person)
	if watcher is GuardDuty and (watcher as GuardDuty).is_active():
		return false
	# Only a witness or guard may hold him with high priority.
	return not is_instance_valid(person.controller) or person.controller == watcher \
			or person._control_priority < ACCIDENT_PRIORITY or person.controller is Routine


func can_be_done_by(actor: Node3D) -> bool:
	if not can_perform():
		return false
	if _is_busy_with_this(actor):
		return _is_behind(actor, SWING_ANGLE)
	return _sneaked >= SNEAK_TIME and _is_behind(actor, HALF_ANGLE) \
			and Reach.flat_distance(actor.global_position, person.global_position) <= DISTANCE


func _is_behind(actor: Node3D, half_angle: float) -> bool:
	var offset := actor.global_position - person.global_position
	offset.y = 0.0
	return offset.length() < 0.05 or offset.angle_to(person.global_basis.z) <= deg_to_rad(half_angle)


## Standing still behind him, following him or heading straight for his back. Not fast.
func _is_sneaking(player: Consultant) -> bool:
	var toward := person.global_position - player.global_position
	toward.y = 0.0
	if toward.length() > DISTANCE + 0.5 or not _is_behind(player, HALF_ANGLE):
		return false
	var velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if velocity.length() < STILL:
		return true
	return velocity.length() <= player.speed + 0.1 and velocity.normalized().dot(toward.normalized()) > 0.75


func _do(actor: Node3D) -> bool:
	if not person.knock_out(SECONDS):
		return false
	Sfx.play(person, &"clang", global_position, -4.0, 0.75)
	Sfx.play(person, &"impact", global_position, -10.0, 1.3)
	actor.get_tree().call_group("camera_rig", "shake", 0.08)
	return true
