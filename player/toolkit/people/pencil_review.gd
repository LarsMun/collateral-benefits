class_name PencilReview
extends PersonSabotage
## Concluding the review with a full stop. This is no accident: whoever finds the body
## calls security.

const CAUSE := Person.PENCIL_DEATH


func _init() -> void:
	label = "ACTION_REVIEW"
	work_time = 1.2
	clip = PeopleClips.REVIEW
	icon = &"pencil"


func can_perform() -> bool:
	return actions.is_down() and person.is_unconscious() and actions.is_lying()


func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and actions.is_within_reach_of(actor)


func _do(actor: Node3D) -> bool:
	ReviewForm.pin_to(person)
	PeopleClips.play(person.look, PeopleClips.KICK, 0.05)
	person.health.take_damage(INF, CAUSE)
	Sfx.play(person, &"stamp", global_position, -4.0)
	Speech.say(actor, Texts.pick("CONSULTANT_VERDICT"))
	return true


func is_violent() -> bool:
	return true
