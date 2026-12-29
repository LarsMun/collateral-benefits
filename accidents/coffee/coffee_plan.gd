class_name CoffeePlan
extends RefCounted
## The steps for the coffee machine: agent, lid, refilling. In any
## order. After that the machine strikes whoever happens to come, or someone of choice
## with a cup on his desk. With more machines, a step counts on any of them. All
## texts are codes, see ChairPlan.

const DESCALER := &"descaler"
const FLAP := &"flap"
const FILL := &"fill"
const CART_PLACE := Vector3(0.36, 0.945, -0.05)


## Also sets out the agent, and everything for reporting and serving. Null
## without a coffee machine or a cleaning cart for the agent.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	var tree := level.get_tree()
	var machines := all_machines(tree)
	var cart := tree.get_first_node_in_group("cleaning_carts") as Node3D
	if machines.is_empty() or cart == null:
		return null
	for coffee in machines:
		CoffeeFault.put_on(coffee)
		var take := TakeCup.new()
		take.name = "TakeCup"
		coffee.add_child(take)
	var panel := level.get_node_or_null("PatchPanel") as PatchPanel
	if panel != null:
		DeskCup.place_all(tree, machines, panel)
	TakeSupply.place(cart, CoffeeSabotage.DESCALER, "ACTION_TAKE_DESCALER", CART_PLACE, _can(machines[0]))
	var steps: Array[PlanStep] = [
		PlanStep.new(DESCALER, "PLAN_COFFEE_DESCALER_NOTE", PlanStep.hints("PLAN_COFFEE_DESCALER_HINT"),
				"PLAN_COFFEE_DESCALER_COMMENT",
				func() -> bool: return is_instance_valid(player) and Items.of(player).has(CoffeeSabotage.DESCALER)),
		PlanStep.new(FLAP, "PLAN_COFFEE_FLAP_NOTE", PlanStep.hints("PLAN_COFFEE_FLAP_HINT"),
				"PLAN_COFFEE_FLAP_COMMENT",
				func() -> bool: return machines.any(func(coffee: CoffeeAccident) -> bool:
					return is_instance_valid(coffee) and coffee.is_flap_open)),
		PlanStep.new(FILL, "PLAN_COFFEE_FILL_NOTE", PlanStep.hints("PLAN_COFFEE_FILL_HINT"),
				"PLAN_COFFEE_FILL_COMMENT",
				func() -> bool: return machines.any(func(coffee: CoffeeAccident) -> bool:
					return is_instance_valid(coffee) and (coffee.get_node("DescaleSabotage") as Sabotage).is_done)),
	]
	return AccidentPlan.new(&"coffee", steps, "PLAN_COFFEE_TITLE")


## The accident of every coffee machine in the level.
static func all_machines(tree: SceneTree) -> Array[CoffeeAccident]:
	var result: Array[CoffeeAccident] = []
	for machine in tree.get_nodes_in_group("coffee_machines"):
		var coffee := machine.get_node_or_null(^"CoffeeAccident") as CoffeeAccident
		if coffee != null:
			result.append(coffee)
	return result


## The same jerrycan as the one that will stand on the machine later, a bit smaller.
static func _can(coffee: CoffeeAccident) -> Node3D:
	var can: Node3D = coffee.get_node("Can").duplicate()
	can.visible = true
	can.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3.ZERO)
	return can
