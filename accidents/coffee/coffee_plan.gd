class_name CoffeePlan
extends RefCounted
## The steps for the coffee machine: agent, lid, refilling. In any
## order. After that the machine strikes whoever happens to come, or someone of choice
## with a cup on his desk. All texts are codes, see ChairPlan.

const DESCALER := &"descaler"
const FLAP := &"flap"
const FILL := &"fill"
const COFFEE := ^"Floor/Rooms/Canteen/Furniture/CoffeeMachine/CoffeeAccident"
const CART := ^"Floor/Rooms/Toilets/Furniture/CleaningCart"
const CART_PLACE := Vector3(0.36, 0.945, -0.05)


## Also sets out the agent, and everything for reporting and serving.
static func create(player: Node3D, level: Node) -> AccidentPlan:
	var coffee := level.get_node_or_null(COFFEE) as CoffeeAccident
	var sabotage: Sabotage = null
	if coffee != null:
		sabotage = coffee.get_node("DescaleSabotage")
		CoffeeFault.put_on(coffee)
		var take := TakeCup.new()
		take.name = "TakeCup"
		coffee.add_child(take)
		var panel := level.get_node_or_null("PatchPanel") as PatchPanel
		if panel != null:
			DeskCup.place_all(level.get_tree(), coffee, panel)
		var cart := level.get_node_or_null(CART) as Node3D
		if cart != null:
			TakeSupply.place(cart, CoffeeSabotage.DESCALER, "ACTION_TAKE_DESCALER", CART_PLACE, _can(coffee))
	var steps: Array[PlanStep] = [
		PlanStep.new(DESCALER, "PLAN_COFFEE_DESCALER_NOTE", ChairPlan.hints("PLAN_COFFEE_DESCALER_HINT"),
				"PLAN_COFFEE_DESCALER_COMMENT",
				func() -> bool: return is_instance_valid(player) and Items.of(player).has(CoffeeSabotage.DESCALER)),
		PlanStep.new(FLAP, "PLAN_COFFEE_FLAP_NOTE", ChairPlan.hints("PLAN_COFFEE_FLAP_HINT"),
				"PLAN_COFFEE_FLAP_COMMENT",
				func() -> bool: return is_instance_valid(coffee) and coffee.is_flap_open),
		PlanStep.new(FILL, "PLAN_COFFEE_FILL_NOTE", ChairPlan.hints("PLAN_COFFEE_FILL_HINT"),
				"PLAN_COFFEE_FILL_COMMENT",
				func() -> bool: return is_instance_valid(sabotage) and sabotage.is_done),
	]
	return AccidentPlan.new(&"coffee", steps, "PLAN_COFFEE_TITLE")


## The same jerrycan as the one that will stand on the machine later, a bit smaller.
static func _can(coffee: CoffeeAccident) -> Node3D:
	var can: Node3D = coffee.get_node("Can").duplicate()
	can.visible = true
	can.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3.ZERO)
	return can
