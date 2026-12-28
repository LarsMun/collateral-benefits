class_name ChairPlan
extends RefCounted
## De drie stappen voor de bureaustoel: gereedschap, onderdeel, gelegenheid.
## Alle teksten zijn codes; wie ze toont, vertaalt met Texts.one.

const TOOL := &"tool"
const PART := &"part"
const OPPORTUNITY := &"opportunity"



static func create(player: Node3D, workstation: Node3D) -> AccidentPlan:
	var has := func(item: StringName) -> bool:
		return is_instance_valid(player) and Items.of(player).has(item)
	var steps: Array[PlanStep] = [
		PlanStep.new(TOOL, "PLAN_CHAIR_TOOL_NOTE", hints("PLAN_CHAIR_TOOL_HINT"),
				"PLAN_CHAIR_TOOL_COMMENT",
				has.bind(&"wrench")),
		PlanStep.new(PART, "PLAN_CHAIR_PART_NOTE", hints("PLAN_CHAIR_PART_HINT"),
				"PLAN_CHAIR_PART_COMMENT",
				has.bind(&"gas_spring")),
		PlanStep.new(OPPORTUNITY, "PLAN_CHAIR_OPPORTUNITY_NOTE", hints("PLAN_CHAIR_OPPORTUNITY_HINT"),
				"PLAN_CHAIR_OPPORTUNITY_COMMENT",
				func() -> bool: return is_instance_valid(workstation) and ChairSabotage.is_deserted(workstation)),
	]
	return AccidentPlan.new(&"office_chair", steps, "PLAN_CHAIR_TITLE")


## De codes van alle varianten; PlanStep kiest er één.
static func hints(key: String) -> Array[String]:
	var codes: Array[String] = []
	for i in Texts.count(key):
		codes.append("%s_%d" % [key, i + 1])
	return codes
