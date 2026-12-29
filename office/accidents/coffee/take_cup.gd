class_name TakeCup
extends Sabotage
## Taking the cup that was set out, for on someone's desk (see DeskCup). Anyone may
## see someone getting coffee.

const CUP := &"coffee_cup"

@onready var _coffee: CoffeeAccident = get_parent()


func _ready() -> void:
	super()
	label = "ACTION_CUP_TAKE"
	work_time = 0.4
	position = (_coffee.get_node("CupSabotage") as Node3D).position


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return _coffee.cup.phase == Accident.Phase.ARMED


func blocked_reason(actor: Node3D) -> String:
	return Texts.one("BLOCKED_ONE_CUP") if Items.of(actor).has(CUP) else ""


## Without super(): that would produce witnesses.
func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	_coffee.take_cup()
	Items.of(actor).add(CUP)
	performed.emit()
	return true
