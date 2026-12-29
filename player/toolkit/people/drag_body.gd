class_name DragBody
extends PersonSabotage
## Grabbing someone by the feet. BodyGrip does the dragging itself.


func _init() -> void:
	label = "ACTION_DRAG"
	work_time = 0.25
	icon = &"drag"


func can_perform() -> bool:
	return actions.is_down() and actions.is_lying()


func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and actions.is_within_reach_of(actor) \
			and actor is Consultant and not (actor as Consultant).grip.is_dragging()


func _do(actor: Node3D) -> bool:
	(actor as Consultant).grip.take(person)
	return true
