class_name PersonActions
extends Node3D
## Alles wat de speler rechtstreeks met iemand kan doen. Eén per Person:
## PersonActions.attach_to(person). Ligt hij op de grond, dan bepaalt de plek waar
## de speler staat wat E doet: borst fouilleren, voeten slepen, hoofd potlood.

## Hoger ligt een hoofd niet als iemand gewoon op de vloer ligt.
const LYING_HEIGHT := 0.5
## Pas als hij zo lang stilligt, is een ongeval echt klaar met hem.
const SETTLE_TIME := 0.3
const FALL_TURN_TIME := 0.45
const BODY_LENGTH := 1.75
## Van de liggende houding naar die waaruit hij overeind krabbelt.
const GET_UP_SHIFT := 0.55
const GET_UP_FROM := 1.4
const WAKE_LINES: Array[String] = ["Ik was even in overleg.", "Is de vergadering al voorbij?",
		"Heb ik iets gemist? Nee zeker.", "Ik sloot mijn ogen om na te denken."]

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


## Uitgeschakeld, en zijn lichaam is er nog.
func is_down() -> bool:
	if not person.is_helpless() or person.is_hidden or not person.is_visible_in_tree():
		return false
	var rig := person.look.get_node_or_null("Rig") as Node3D
	return person.look.visible and rig != null and rig.visible


## Klaar met vallen.
func has_settled() -> bool:
	return _still >= SETTLE_TIME


## Voor wie hem zelf ergens neerlegt.
func stop_turning() -> void:
	if _turn != null:
		_turn.kill()
		_turn = null


## Ligt languit op de vloer, en niets anders is nog met hem bezig.
func is_lying() -> bool:
	if not has_settled():
		return false
	var feet := _feet()
	return _last_head.y - person.global_position.y < LYING_HEIGHT and feet.y - person.global_position.y < LYING_HEIGHT \
			and Reach.flat_distance(_last_head, feet) > 0.7


## Op dezelfde vloer. Wie uit het raam ligt, ligt ergens anders.
func is_within_reach_of(actor: Node3D) -> bool:
	return absf(person.look.bone_position("Hips").y - actor.global_position.y) < 1.0


func _physics_process(delta: float) -> void:
	_wake_line_left -= delta
	if _wake_line_left <= 0.0 and _wake_line_left + delta > 0.0 and not person.is_helpless():
		Speech.say(person, WAKE_LINES.pick_random())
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


## Hij valt achterover. Draai hem zo dat hij niet in een muur of kast valt.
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


## Overeind krabbelen vanaf de plek waar hij lag. Hij weet niet wie het deed.
func _on_woke_up() -> void:
	stop_turning()
	person.global_position += person.global_basis.z * GET_UP_SHIFT
	person.reset_physics_interpolation()
	person.look.play(CharacterLook.Action.SLIP)
	person.look._player.seek(GET_UP_FROM, true)
	_wake_line_left = CharacterLook.SLIP_DOWN.y
