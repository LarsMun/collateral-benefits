class_name ComputerPlan
extends RefCounted
## De stappen voor de computer: nummer, stroom eraf, kabel. Wie het nummer
## overneemt, kiest daarmee het slachtoffer. Alle teksten zijn codes, zie ChairPlan.

const NUMBER := &"number"
const OFFLINE := &"offline"
const CABLE := &"cable"


static func create(_player: Node3D, level: Node) -> AccidentPlan:
	var panel := level.get_node_or_null("PatchPanel") as PatchPanel
	var steps: Array[PlanStep] = [
		PlanStep.new(NUMBER, "PLAN_COMPUTER_NUMBER_NOTE", ChairPlan.hints("PLAN_COMPUTER_NUMBER_HINT"),
				"PLAN_COMPUTER_NUMBER_COMMENT",
				func() -> bool: return is_instance_valid(panel) and panel.noted != null),
		PlanStep.new(OFFLINE, "PLAN_COMPUTER_OFFLINE_NOTE", ChairPlan.hints("PLAN_COMPUTER_OFFLINE_HINT"),
				"PLAN_COMPUTER_OFFLINE_COMMENT",
				func() -> bool: return is_instance_valid(panel) and panel.offline != null),
		PlanStep.new(CABLE, "PLAN_COMPUTER_CABLE_NOTE", ChairPlan.hints("PLAN_COMPUTER_CABLE_HINT"),
				"PLAN_COMPUTER_CABLE_COMMENT",
				func() -> bool: return is_instance_valid(level) and _is_cable_open(level.get_tree())),
	]
	return AccidentPlan.new(&"computer", steps, "PLAN_COMPUTER_TITLE")


static func _is_cable_open(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("sabotages").any(func(node: Node) -> bool:
		return node is ComputerSabotage and node.is_done)
