class_name PlanStep
extends RefCounted
## One step of an AccidentPlan. A goal, never a prescribed action.
## All texts are codes; whoever shows them translates them.

var id: StringName
## Goes on the clipboard as soon as the step is completed.
var note: String
## Dry direction, not the solution.
var hint: String
## What the AI says when the step is completed.
var comment: String
## Returns a bool: has the goal been reached now?
var condition: Callable

var is_done: bool = false
var is_hinted: bool = false


## One of the hints applies per round.
func _init(new_id: StringName, new_note: String, hints: Array[String], new_comment: String,
		new_condition: Callable) -> void:
	id = new_id
	note = new_note
	hint = hints.pick_random()
	comment = new_comment
	condition = new_condition


## The codes of all variants; PlanStep picks one.
static func hints(key: String) -> Array[String]:
	var codes: Array[String] = []
	for i in Texts.count(key):
		codes.append("%s_%d" % [key, i + 1])
	return codes
