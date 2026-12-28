class_name SudsPlan
extends RefCounted
## De stappen voor het zeepsop: sop op de goede plek, bord weg, en haast. Alle
## teksten zijn codes, zie ChairPlan.

const SPILL := &"spill"
const SIGN := &"sign"
const RUSH := &"rush"
const BUCKET := ^"Floor/Rooms/Toiletten/Furniture/Bucket/SudsBucket"


## Geeft de schoonmaker ook zijn waarschuwingsbord.
static func create(_player: Node3D, level: Node) -> AccidentPlan:
	var bucket := level.get_node_or_null(BUCKET) as SudsBucket
	var board := FloorSign.place(level) if bucket != null else null
	if board != null:
		bucket.board = board
	var steps: Array[PlanStep] = [
		PlanStep.new(SPILL, "PLAN_SUDS_SPILL_NOTE", ChairPlan.hints("PLAN_SUDS_SPILL_HINT"),
				"PLAN_SUDS_SPILL_COMMENT",
				func() -> bool: return is_instance_valid(bucket) and bucket.has_spilled),
		PlanStep.new(SIGN, "PLAN_SUDS_SIGN_NOTE", ChairPlan.hints("PLAN_SUDS_SIGN_HINT"),
				"PLAN_SUDS_SIGN_COMMENT",
				func() -> bool: return is_instance_valid(board) and board.was_taken),
		PlanStep.new(RUSH, "PLAN_SUDS_RUSH_NOTE", ChairPlan.hints("PLAN_SUDS_RUSH_HINT"),
				"PLAN_SUDS_RUSH_COMMENT",
				func() -> bool: return is_instance_valid(level) and _is_rushing(level.get_tree())),
	]
	return AccidentPlan.new(&"suds", steps, "PLAN_SUDS_TITLE")


## Rent er iemand terwijl er ergens sop ligt zonder bord?
static func _is_rushing(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("suds_puddles").any(func(puddle: SudsPuddle) -> bool: return not puddle.is_marked()) \
			and tree.get_nodes_in_group("staff").any(SudsPuddle.is_running)
