class_name StashBody
extends Sabotage
## Putting a body in the broom cupboard, or taking it out again.

const PUT_IN := "ACTION_STASH"
const TAKE_OUT := "ACTION_UNSTASH"

@export var closet: BroomCloset


func _init() -> void:
	label = PUT_IN
	work_time = 0.6


func _process(_delta: float) -> void:
	label = PUT_IN if closet.occupant == null else TAKE_OUT


func can_perform() -> bool:
	return not closet.is_moving()


## One person per cupboard: dragging only into an empty one, taking only out of a full one.
func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and actor is Consultant \
			and (actor as Consultant).grip.is_dragging() == (closet.occupant == null)


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	var grip := (actor as Consultant).grip
	if closet.occupant != null:
		closet.take_out()
	else:
		var person := grip.person
		grip.let_go()
		closet.put_in(person)
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true
