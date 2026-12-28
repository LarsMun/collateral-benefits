class_name StashBody
extends Sabotage
## Een lichaam in de bezemkast zetten, of het er weer uit halen.

const PUT_IN := "in de kast leggen"
const TAKE_OUT := "uit de kast halen"

@export var closet: BroomCloset


func _init() -> void:
	label = PUT_IN
	work_time = 0.6


func _process(_delta: float) -> void:
	label = PUT_IN if closet.occupant == null else TAKE_OUT


func can_perform() -> bool:
	return not closet.is_moving()


## Eén persoon per kast: slepen kan alleen naar een lege, halen alleen uit een volle.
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
