class_name PersonActions
extends Node3D
## Everything the player can do directly to someone. One per Person:
## PersonActions.attach_to(person). If he lies on the ground, the place where
## the player stands decides what E does: chest frisk, feet drag, head pencil.

## A head lies no higher than this when someone simply lies on the floor.
const LYING_HEIGHT := 0.5
## Only when he has lain still this long is an accident really done with him.
const SETTLE_TIME := 0.3
const FALL_TURN_TIME := 0.45
const BODY_LENGTH := 1.75
## From the lying pose to the one from which he scrambles up.
const GET_UP_SHIFT := 0.55
const GET_UP_FROM := 1.4

var person: Person
var knock_out := KnockOut.new()
var frisk := Frisk.new()
var drag := DragBody.new()
var review := PencilReview.new()

var _still: float = 0.0
var _last_head: Vector3
var _turn: Tween
var _wake_line_left: float = 0.0


static func attach_to(someone: Person) -> PersonActions:
	var actions := PersonActions.new()
	actions.name = "PersonActions"
	actions.person = someone
	someone.add_child(actions)
	return actions


static func of(someone: Person) -> PersonActions:
	return someone.get_node_or_null("PersonActions") as PersonActions


func _ready() -> void:
	for sabotage: PersonSabotage in [knock_out, frisk, drag, review]:
		sabotage.actions = self
		sabotage.person = person
		add_child(sabotage)
	frisk.name = "Frisk"
	var stars := DizzyStars.new()
	stars.person = person
	add_child(stars)
	person.knocked_out.connect(_on_knocked_out)
	person.woke_up.connect(_on_woke_up)


## Taken out, and his body is still there.
func is_down() -> bool:
	if not person.is_helpless() or person.is_hidden or not person.is_visible_in_tree() \
			or person.look.is_falling():
		return false
	var rig := person.look.get_node_or_null("Rig") as Node3D
	return person.look.visible and rig != null and rig.visible


## Done falling.
func has_settled() -> bool:
	return _still >= SETTLE_TIME


## For whoever lays him down somewhere himself.
func stop_turning() -> void:
	if _turn != null:
		_turn.kill()
		_turn = null


## Lies stretched out on the floor, and nothing else is busy with him any more.
func is_lying() -> bool:
	if not has_settled():
		return false
	if person.look.is_limp:
		return true
	var feet := _feet()
	return _last_head.y - person.global_position.y < LYING_HEIGHT and feet.y - person.global_position.y < LYING_HEIGHT \
			and Reach.flat_distance(_last_head, feet) > 0.7


## On the same floor. Whoever lies out of the window lies somewhere else.
func is_within_reach_of(actor: Node3D) -> bool:
	return absf(person.look.bone_position("Hips").y - actor.global_position.y) < 1.0


func _physics_process(delta: float) -> void:
	_wake_line_left -= delta
	if _wake_line_left <= 0.0 and _wake_line_left + delta > 0.0 and not person.is_helpless():
		Speech.say(person, Texts.pick("STAFF_WAKE"))
	if not is_down():
		_still = 0.0
		return
	var head := person.look.bone_position("Head")
	_still = _still + delta if head.distance_to(_last_head) < 0.01 else 0.0
	_last_head = head
	var lift := Vector3.UP * 0.25
	frisk.global_position = person.look.bone_position("Torso") + lift
	drag.global_position = _feet() + lift
	review.global_position = head + lift


func _feet() -> Vector3:
	return (person.look.bone_position("Foot.L") + person.look.bone_position("Foot.R")) / 2.0


## He falls backwards. Turn him so that he does not fall into a wall or cupboard.
func _on_knocked_out() -> void:
	_still = 0.0
	if person.look.action != CharacterLook.Action.DEAD or person.look._player.current_animation != "dead":
		return
	var angle := _free_angle()
	if is_equal_approx(angle, person.rotation.y):
		return
	_turn = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_turn.tween_property(person, "rotation:y", angle, FALL_TURN_TIME)


func _free_angle() -> float:
	for i in 13:
		for side: float in [1.0, -1.0]:
			var angle := person.rotation.y + side * i * PI / 12.0
			var from := person.global_position + Vector3.UP * 0.25
			var to := from + Vector3.BACK.rotated(Vector3.UP, angle) * BODY_LENGTH
			var ray := PhysicsRayQueryParameters3D.create(from, to, person.collision_mask)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return angle
	return person.rotation.y


## Scrambling up from the place where he lay. He does not know who did it.
func _on_woke_up() -> void:
	stop_turning()
	person.global_position += person.global_basis.z * GET_UP_SHIFT
	person.reset_physics_interpolation()
	person.look.play(CharacterLook.Action.SLIP)
	person.look._player.seek(GET_UP_FROM, true)
	_wake_line_left = CharacterLook.SLIP_DOWN.y
