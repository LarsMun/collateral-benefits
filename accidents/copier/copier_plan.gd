class_name CopierPlan
extends RefCounted
## The steps for the copier: panel key, safety, and a
## print job in the name of whoever the player chose. All texts are codes, see
## ChairPlan.

const KEY := &"key"
const GUARD := &"guard"
const PRINT := &"print"


## Also hangs up the key and gives the machine the numbers of the workstations.
## Null without a copier, a key cabinet or a server room.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	var tree := level.get_tree()
	var copier := tree.get_first_node_in_group("copiers")
	var accident := copier.get_node_or_null(^"CopierAccident") as CopierAccident if copier != null else null
	var panel := level.get_node_or_null("PatchPanel") as PatchPanel
	if accident == null or panel == null or Spot.of_kind(tree, Spot.Kind.SERVER).is_empty() \
			or TakePanelKey.place(level) == null:
		return null
	var sabotage: Sabotage = accident.get_node("Sabotage")
	var order: PrintOrder = accident.get_node("PrintOrder")
	order.panel = panel
	var steps: Array[PlanStep] = [
		PlanStep.new(KEY, "PLAN_COPIER_KEY_NOTE", PlanStep.hints("PLAN_COPIER_KEY_HINT"),
				"PLAN_COPIER_KEY_COMMENT",
				func() -> bool: return is_instance_valid(player) and Items.of(player).has(TakePanelKey.ITEM)),
		PlanStep.new(GUARD, "PLAN_COPIER_GUARD_NOTE", PlanStep.hints("PLAN_COPIER_GUARD_HINT"),
				"PLAN_COPIER_GUARD_COMMENT",
				func() -> bool: return is_instance_valid(sabotage) and sabotage.is_done),
		PlanStep.new(PRINT, "PLAN_COPIER_PRINT_NOTE", PlanStep.hints("PLAN_COPIER_PRINT_HINT"),
				"PLAN_COPIER_PRINT_COMMENT",
				func() -> bool: return is_instance_valid(order) and order.has_sent),
	]
	return AccidentPlan.new(&"copier", steps, "PLAN_COPIER_TITLE")
