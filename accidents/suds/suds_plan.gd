class_name SudsPlan
extends RefCounted
## The steps for the suds: suds in the right spot, sign gone, and hurry. All
## texts are codes, see ChairPlan.

const SPILL := &"spill"
const SIGN := &"sign"
const RUSH := &"rush"


## Also gives the cleaner his warning sign. Null without a bucket or a sign.
static func create(_player: Node3D, level: Node) -> AccidentPlan:
	var furniture := level.get_tree().get_first_node_in_group("cleaning_buckets")
	var bucket := furniture.get_node_or_null(^"SudsBucket") as SudsBucket if furniture != null else null
	var board := FloorSign.place(level) if bucket != null else null
	if board == null:
		return null
	bucket.board = board
	var steps: Array[PlanStep] = [
		PlanStep.new(SPILL, "PLAN_SUDS_SPILL_NOTE", PlanStep.hints("PLAN_SUDS_SPILL_HINT"),
				"PLAN_SUDS_SPILL_COMMENT",
				func() -> bool: return is_instance_valid(bucket) and bucket.has_spilled),
		PlanStep.new(SIGN, "PLAN_SUDS_SIGN_NOTE", PlanStep.hints("PLAN_SUDS_SIGN_HINT"),
				"PLAN_SUDS_SIGN_COMMENT",
				func() -> bool: return is_instance_valid(board) and board.was_taken),
		PlanStep.new(RUSH, "PLAN_SUDS_RUSH_NOTE", PlanStep.hints("PLAN_SUDS_RUSH_HINT"),
				"PLAN_SUDS_RUSH_COMMENT",
				func() -> bool: return is_instance_valid(level) and _is_rushing(level.get_tree())),
	]
	return AccidentPlan.new(&"suds", steps, "PLAN_SUDS_TITLE")


## Is anyone running while there are suds somewhere without a sign?
static func _is_rushing(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("suds_puddles").any(func(puddle: SudsPuddle) -> bool: return not puddle.is_marked()) \
			and tree.get_nodes_in_group("staff").any(SudsPuddle.is_running)
