class_name WindowPlan
extends RefCounted
## De drie stappen voor het raam: gereedschap, sponning, frisse lucht. In vrije
## volgorde. Alle teksten zijn codes, zie ChairPlan.

const TOOL := &"tool"
const FRAME := &"frame"
const AIR := &"air"


## Hangt ook de radiatorknoppen op, want zonder warmte gaat niemand naar het raam.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	var heating := Heating.place(level)
	var sabotage: Sabotage = null
	if heating != null:
		sabotage = level.get_node_or_null(NodePath(String(Heating.SHELL) + "/LooseWindow/WindowAccident/Sabotage"))
	var steps: Array[PlanStep] = [
		PlanStep.new(TOOL, "PLAN_WINDOW_TOOL_NOTE", ChairPlan.hints("PLAN_WINDOW_TOOL_HINT"),
				"PLAN_WINDOW_TOOL_COMMENT",
				func() -> bool: return is_instance_valid(player) and WindowSabotage.has_screwdriver(player)),
		PlanStep.new(FRAME, "PLAN_WINDOW_FRAME_NOTE", ChairPlan.hints("PLAN_WINDOW_FRAME_HINT"),
				"PLAN_WINDOW_FRAME_COMMENT",
				func() -> bool: return is_instance_valid(sabotage) and sabotage.is_done),
		PlanStep.new(AIR, "PLAN_WINDOW_AIR_NOTE", ChairPlan.hints("PLAN_WINDOW_AIR_HINT"),
				"PLAN_WINDOW_AIR_COMMENT",
				func() -> bool: return is_instance_valid(heating) and heating.has_lured),
	]
	return AccidentPlan.new(&"window", steps, "PLAN_WINDOW_TITLE")
