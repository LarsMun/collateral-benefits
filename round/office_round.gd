class_name OfficeRound
extends Node
## One round of play, as the level places it: puts together its parts and
## answers for them. RoundSetup builds the round on the level, RoundState keeps
## how it stands, RoundPay what it pays and RoundEnd how it ends.

const TARGET_FEE := RoundPay.TARGET_FEE
const ACCIDENT_BONUS := RoundPay.ACCIDENT_BONUS
const PLAN_BONUS := RoundPay.PLAN_BONUS
const EXTRA_FEE := RoundPay.EXTRA_FEE

@export var assignment: Assignment
## Which accidents take part, by the cause of their plan. The office has all of them.
@export var accidents: Array[StringName] = RoundSetup.ALL_ACCIDENTS.duplicate():
	set(value):
		accidents = value
		setup.accidents = value
## Off for tests that set up one accident themselves.
@export var with_furniture_accidents: bool = true:
	set(value):
		with_furniture_accidents = value
		setup.with_furniture_accidents = value

var setup := RoundSetup.new()
var state := RoundState.new()
var pay := RoundPay.new()
var end := RoundEnd.new()

var alarms: int:
	get:
		return state.alarms
var is_over: bool:
	get:
		return state.is_over
## All targets are gone; he only has to get away.
var is_won: bool:
	get:
		return state.is_won
## The plans of this round, from the moment the staff is there.
var plans: Array[AccidentPlan]:
	get:
		return setup.plans
## The first one: the office chair. Null until the staff is there.
var plan: AccidentPlan:
	get:
		return null if plans.is_empty() else plans[0]


func _init() -> void:
	setup.name = "Setup"
	state.name = "State"
	pay.name = "Pay"
	pay.setup = setup
	end.name = "End"
	end.state = state
	end.pay = pay
	setup.exit_taken.connect(end.leave)
	for part: Node in [setup, state, pay, end]:
		add_child(part)


func _enter_tree() -> void:
	add_to_group("office_round")
	for part: Node in [setup, state, pay]:
		part.set(&"assignment", assignment)
	setup.level = get_parent()
	end.level = get_parent()


## What he gets if he leaves now.
func earnings() -> int:
	return pay.earnings()


## Extra victims. Hired guards do not count as staff.
func vacancies() -> int:
	return pay.vacancies()


## Everyone who saw the player do something and is still alive.
func witnesses() -> Array[Person]:
	return pay.witnesses()


static func report(cause: StringName, person_name: String) -> String:
	return RoundState.report(cause, person_name)


static func method(cause: StringName) -> String:
	return RoundEnd.method(cause)
