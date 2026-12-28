class_name PlanStep
extends RefCounted
## Eén stap van een AccidentPlan. Een doel, nooit een voorgeschreven handeling.
## Alle teksten zijn codes; wie ze toont, vertaalt.

var id: StringName
## Komt op het klembord zodra de stap is voltooid.
var note: String
## Droge richting, niet de oplossing.
var hint: String
## Wat de AI zegt als de stap is voltooid.
var comment: String
## Geeft een bool: is het doel nu bereikt?
var condition: Callable

var is_done: bool = false
var is_hinted: bool = false


## Van de hints geldt er per ronde één.
func _init(new_id: StringName, new_note: String, hints: Array[String], new_comment: String,
		new_condition: Callable) -> void:
	id = new_id
	note = new_note
	hint = hints.pick_random()
	comment = new_comment
	condition = new_condition
