class_name ChairPlan
extends RefCounted
## The three steps for the office chair: tool, part, opportunity.
## All texts are codes; whoever shows them translates them with Texts.one.

const TOOL := &"tool"
const PART := &"part"
const OPPORTUNITY := &"opportunity"

const NEEDS: Array[StringName] = [&"wrench", &"gas_spring"]


## Null without a workstation, or when the level hands out no wrench or gas spring.
static func create(player: Node3D, workstation: Node3D) -> AccidentPlan:
	if workstation == null or not NEEDS.all(func(item: StringName) -> bool:
			return Items.can_be_got(workstation.get_tree(), item)):
		return null
	var has := func(item: StringName) -> bool:
		return is_instance_valid(player) and Items.of(player).has(item)
	var steps: Array[PlanStep] = [
		PlanStep.new(TOOL, "PLAN_CHAIR_TOOL_NOTE", PlanStep.hints("PLAN_CHAIR_TOOL_HINT"),
				"PLAN_CHAIR_TOOL_COMMENT",
				has.bind(NEEDS[0])),
		PlanStep.new(PART, "PLAN_CHAIR_PART_NOTE", PlanStep.hints("PLAN_CHAIR_PART_HINT"),
				"PLAN_CHAIR_PART_COMMENT",
				has.bind(NEEDS[1])),
		PlanStep.new(OPPORTUNITY, "PLAN_CHAIR_OPPORTUNITY_NOTE", PlanStep.hints("PLAN_CHAIR_OPPORTUNITY_HINT"),
				"PLAN_CHAIR_OPPORTUNITY_COMMENT",
				func() -> bool: return is_instance_valid(workstation) and EmptyRoom.is_deserted(workstation)),
	]
	return AccidentPlan.new(&"office_chair", steps, "PLAN_CHAIR_TITLE")
