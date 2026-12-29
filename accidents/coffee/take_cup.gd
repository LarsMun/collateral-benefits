class_name TakeCup
extends Sabotage
## Taking the cup that was set out, for on someone's desk (see DeskCup). Anyone may
## see someone getting coffee.

const CUP := &"coffee_cup"
## Meta on whoever carries a cup: the machine it came from.
const SOURCE := &"coffee_cup_source"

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
	actor.set_meta(SOURCE, _coffee)
	performed.emit()
	return true


## The machine the cup he carries came from, or fallback if nobody knows.
static func source_of(actor: Node3D, fallback: CoffeeAccident) -> CoffeeAccident:
	var source: Variant = actor.get_meta(SOURCE) if actor.has_meta(SOURCE) else null
	return source if is_instance_valid(source) and source is CoffeeAccident else fallback
