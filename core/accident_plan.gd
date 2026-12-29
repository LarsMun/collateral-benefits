class_name AccidentPlan
extends Node
## The steps that make an accident possible, in any order. The player sees
## only hints; what he completes goes on his clipboard and stays there.
## Every accident makes its own plan, see ChairPlan. Group: "accident_plan".

signal step_completed(step: PlanStep)
signal completed

const CHECK_INTERVAL := 0.2

## Code of the name on the clipboard.
var title: String
## Cause the client wants to see, the same as Accident.cause.
var cause: StringName
var steps: Array[PlanStep] = []

var _check_left: float = 0.0


func _init(new_cause: StringName = &"", new_steps: Array[PlanStep] = [], new_title: String = "") -> void:
	title = new_title
	cause = new_cause
	steps = new_steps
	_show_next_hint()


func _ready() -> void:
	add_to_group("accident_plan")


func done_count() -> int:
	return steps.filter(func(step: PlanStep) -> bool: return step.is_done).size()


func is_complete() -> bool:
	return not steps.is_empty() and done_count() == steps.size()


func step(id: StringName) -> PlanStep:
	for candidate in steps:
		if candidate.id == id:
			return candidate
	return null


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_INTERVAL
		check()


## Checks whether something succeeded. Happens by itself a few times per second.
func check() -> void:
	for candidate in steps:
		if candidate.is_done or not candidate.condition.call():
			continue
		candidate.is_done = true
		_show_next_hint()
		step_completed.emit(candidate)
		if is_complete():
			completed.emit()


## Every completed step reveals the hint of the next one still open.
func _show_next_hint() -> void:
	for candidate in steps:
		if not candidate.is_done and not candidate.is_hinted:
			candidate.is_hinted = true
			return
