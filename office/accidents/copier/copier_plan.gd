class_name CopierPlan
extends RefCounted
## De stappen voor het kopieerapparaat: paneelsleutel, beveiliging, en een
## printopdracht op naam van wie de speler uitkoos. Alle teksten zijn codes, zie
## ChairPlan.

const KEY := &"key"
const GUARD := &"guard"
const PRINT := &"print"
const ACCIDENT := ^"Floor/Rooms/Kopieerruimte/Furniture/Copier/CopierAccident"


## Hangt ook de sleutel op en geeft het apparaat de nummers van de werkplekken.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	TakePanelKey.place(level)
	var accident := level.get_node_or_null(ACCIDENT) as CopierAccident
	var sabotage: Sabotage = accident.get_node("Sabotage") if accident != null else null
	var order: PrintOrder = accident.get_node("PrintOrder") if accident != null else null
	if order != null:
		order.panel = level.get_node_or_null("PatchPanel")
	var steps: Array[PlanStep] = [
		PlanStep.new(KEY, "PLAN_COPIER_KEY_NOTE", ChairPlan.hints("PLAN_COPIER_KEY_HINT"),
				"PLAN_COPIER_KEY_COMMENT",
				func() -> bool: return is_instance_valid(player) and Items.of(player).has(TakePanelKey.ITEM)),
		PlanStep.new(GUARD, "PLAN_COPIER_GUARD_NOTE", ChairPlan.hints("PLAN_COPIER_GUARD_HINT"),
				"PLAN_COPIER_GUARD_COMMENT",
				func() -> bool: return is_instance_valid(sabotage) and sabotage.is_done),
		PlanStep.new(PRINT, "PLAN_COPIER_PRINT_NOTE", ChairPlan.hints("PLAN_COPIER_PRINT_HINT"),
				"PLAN_COPIER_PRINT_COMMENT",
				func() -> bool: return is_instance_valid(order) and order.has_sent),
	]
	return AccidentPlan.new(&"copier", steps, "PLAN_COPIER_TITLE")
