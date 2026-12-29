class_name ComputerPlan
extends RefCounted
## The steps for the computer: number, power off, cable. Whoever copies the number
## chooses the victim with it. All texts are codes, see ChairPlan.

const NUMBER := &"number"
const OFFLINE := &"offline"
const CABLE := &"cable"


## Null without a server room: then there is no number to copy.
static func create(_player: Node3D, level: Node) -> AccidentPlan:
	var panel := level.get_node_or_null("PatchPanel") as PatchPanel
	if panel == null or Spot.of_kind(level.get_tree(), Spot.Kind.SERVER).is_empty():
		return null
	panel.power_changed.connect(func(desk: Workstation, is_on: bool) -> void:
		var accident := _accident_of(desk)
		if accident != null:
			accident.is_powered = is_on)
	panel.plugged_in.connect(func(desk: Workstation) -> void:
		var accident := _accident_of(desk)
		if accident != null:
			accident.greet())
	var steps: Array[PlanStep] = [
		PlanStep.new(NUMBER, "PLAN_COMPUTER_NUMBER_NOTE", PlanStep.hints("PLAN_COMPUTER_NUMBER_HINT"),
				"PLAN_COMPUTER_NUMBER_COMMENT",
				func() -> bool: return is_instance_valid(panel) and panel.noted != null),
		PlanStep.new(OFFLINE, "PLAN_COMPUTER_OFFLINE_NOTE", PlanStep.hints("PLAN_COMPUTER_OFFLINE_HINT"),
				"PLAN_COMPUTER_OFFLINE_COMMENT",
				func() -> bool: return is_instance_valid(panel) and panel.offline != null),
		PlanStep.new(CABLE, "PLAN_COMPUTER_CABLE_NOTE", PlanStep.hints("PLAN_COMPUTER_CABLE_HINT"),
				"PLAN_COMPUTER_CABLE_COMMENT",
				func() -> bool: return is_instance_valid(level) and _is_cable_open(level.get_tree())),
	]
	return AccidentPlan.new(&"computer", steps, "PLAN_COMPUTER_TITLE")


static func _is_cable_open(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("sabotages").any(func(node: Node) -> bool:
		return node is ComputerSabotage and node.is_done)


static func _accident_of(desk: Workstation) -> ComputerAccident:
	return desk.get_node_or_null(^"ComputerAccident") as ComputerAccident if is_instance_valid(desk) else null
