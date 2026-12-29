extends TestCase
## Accidents find their furniture themselves: every piece of a kind gets its
## accident, and an accident whose furniture is missing does not take part.

const LEVEL := preload("res://office/play_office.tscn")
const MACHINE := preload("res://world/furniture/coffee_machine.tscn")

var _level: Node3D
var _round: OfficeRound


## `prepare` changes the level before it enters the tree.
func _start(prepare: Callable) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	prepare.call(_level)
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(30)


func _causes() -> Array[StringName]:
	var result: Array[StringName] = []
	for plan in _round.plans:
		result.append(plan.cause)
	return result


func _remove_group(level: Node, scene_group: StringName) -> void:
	for node in level.find_children("*", "", true, false):
		if scene_group in node.get_groups():
			node.get_parent().remove_child(node)
			node.free()
			return


func test_two_coffee_machines_both_work() -> void:
	await _start(func(level: Node) -> void:
		var second: Node3D = MACHINE.instantiate()
		second.name = "SecondCoffeeMachine"
		var first := level.find_child("CoffeeMachine", true, false) as Node3D
		second.transform = first.transform.translated_local(Vector3(1.2, 0, 0))
		first.get_parent().add_child(second))
	var machines := CoffeePlan.all_machines(get_tree())
	check_equal(machines.size(), 2, "both machines have a coffee accident")
	for coffee in machines:
		check(coffee.get_parent().has_node("CoffeeFault"), "%s has a fault report" % coffee.get_parent().name)
		check(coffee.has_node("TakeCup"), "%s hands out cups" % coffee.get_parent().name)
	check_equal(_causes().count(&"coffee"), 1, "one coffee puzzle on the clipboard")
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var second := machines[1]
	Items.of(player).add(CoffeeSabotage.DESCALER)
	second.open_flap()
	var fill := second.get_node("DescaleSabotage") as Sabotage
	check(fill.perform(player), "the second machine can be refilled")
	check_equal(second.phase, Accident.Phase.ARMED, "the second machine is armed")
	await steps(10)
	var plan: AccidentPlan = _round.plans[_causes().find(&"coffee")]
	check(plan.steps.slice(1).all(func(step: PlanStep) -> bool: return step.is_done), "the plan counts the second machine")


func test_missing_furniture_means_no_plan() -> void:
	await _start(func(level: Node) -> void:
		for scene_group: StringName in [&"cleaning_carts", &"copiers", &"lunch_boxes"]:
			_remove_group(level, scene_group))
	var causes := _causes()
	for cause: StringName in [&"coffee", &"copier", &"cake"]:
		check(not causes.has(cause), "no %s puzzle without its furniture" % cause)
	for cause: StringName in [&"office_chair", &"computer", &"window", &"suds"]:
		check(causes.has(cause), "the %s puzzle still takes part" % cause)
	check(not get_tree().get_first_node_in_group("copiers"), "the copier is really gone")


func test_office_has_every_puzzle() -> void:
	await _start(func(_level: Node) -> void: pass)
	check_equal(_causes(), [&"office_chair", &"computer", &"window", &"copier", &"suds", &"cake", &"coffee"] as Array[StringName],
			"the office level keeps all seven puzzles")
