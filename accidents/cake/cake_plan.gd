class_name CakePlan
extends RefCounted
## The steps for the cake: the agent, a birthday, the cake itself. In any
## order. The birthday decides who gets the first bite. All texts are
## codes, see ChairPlan.

const POISON := &"poison"
const BIRTHDAY := &"birthday"
const CAKE := &"cake"
## On the handyman's lunch box. He thought that was a good spot.
const CRATE := &"lunch_boxes"
const POISON_PLACE := Vector3(-0.14, 0.783, 0.2)


## Also sets out the agent and turns on the birthday list. Null without a
## cake, a lunch box for the agent, a security console or a server room.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	var tree := level.get_tree()
	var cake := tree.get_first_node_in_group("cakes")
	var sabotage := cake.get_node_or_null(^"CakeAccident/Sabotage") as Sabotage if cake != null else null
	var crate := tree.get_first_node_in_group(CRATE) as Node3D
	if sabotage == null or crate == null or Spot.of_kind(tree, Spot.Kind.SERVER).is_empty():
		return null
	var entry := BirthdayEntry.put_in(level, level.get_node_or_null("PatchPanel") as PatchPanel,
			tree.get_first_node_in_group("treat_break") as TreatBreak)
	if entry == null:
		return null
	TakeSupply.place(crate, CakeSabotage.POISON, "ACTION_TAKE_RAT_POISON", POISON_PLACE, _tin())
	var steps: Array[PlanStep] = [
		PlanStep.new(POISON, "PLAN_CAKE_POISON_NOTE", PlanStep.hints("PLAN_CAKE_POISON_HINT"),
				"PLAN_CAKE_POISON_COMMENT",
				func() -> bool: return is_instance_valid(player) and Items.of(player).has(CakeSabotage.POISON)),
		PlanStep.new(BIRTHDAY, "PLAN_CAKE_BIRTHDAY_NOTE", PlanStep.hints("PLAN_CAKE_BIRTHDAY_HINT"),
				"PLAN_CAKE_BIRTHDAY_COMMENT",
				func() -> bool: return is_instance_valid(entry) and entry.has_entered),
		PlanStep.new(CAKE, "PLAN_CAKE_CAKE_NOTE", PlanStep.hints("PLAN_CAKE_CAKE_HINT"),
				"PLAN_CAKE_CAKE_COMMENT",
				func() -> bool: return is_instance_valid(sabotage) and sabotage.is_done),
	]
	return AccidentPlan.new(&"cake", steps, "PLAN_CAKE_TITLE")


## A tin with a cheerful label.
static func _tin() -> Node3D:
	var builder := FurnitureBuilder.new()
	builder.cylinder("accent_mustard", 0.045, 0.16, Vector3.ZERO, 0.004, 16)
	builder.cylinder("plastic_dark", 0.048, 0.025, Vector3(0, 0.16, 0), 0.004, 16)
	builder.box("paper", Vector3(0.075, 0.08, 0.003), Vector3(0, 0.08, 0.045), 0.0)
	var tin := MeshInstance3D.new()
	tin.mesh = builder.build()
	var text := Label3D.new()
	text.text = "SIGN_RAT_POISON"
	text.font_size = 32
	text.pixel_size = 0.0006
	text.modulate = Color(0.1, 0.1, 0.1)
	text.outline_size = 0
	text.shaded = true
	text.position = Vector3(0, 0.08, 0.05)
	tin.add_child(text)
	return tin
