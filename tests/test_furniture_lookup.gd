extends TestCase
## Accidents find their furniture themselves: every piece of a kind gets its
## accident, and an accident whose furniture is missing does not take part.

const LEVEL := preload("res://office/play_office.tscn")
const MACHINE := preload("res://world/furniture/coffee_machine.tscn")
## Where the workshop of the office floor has its sure screwdriver.
const WORKSHOP_SCREWDRIVER := Vector3(3.35, 0, 0.08)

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
	await until(func() -> bool: return _round.has_node("Reinforcements"), 10.0)
	await steps(30)


func _causes() -> Array[StringName]:
	var result: Array[StringName] = []
	for plan in _round.plans:
		result.append(plan.cause)
	return result


## Nodes of this script class anywhere in the level.
func _count(class_of: StringName) -> int:
	return _of_class(class_of).size()


func _of_class(class_of: StringName) -> Array[Node]:
	return _level.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		var script := node.get_script() as Script
		while script != null:
			if script.get_global_name() == class_of:
				return true
			script = script.get_base_script()
		return false)


## Plan, accidents and prompts of this cause are all gone.
func _check_gone(cause: StringName) -> void:
	check(not _causes().has(cause), "no %s puzzle on the clipboard" % cause)
	var left := _of_class(&"Accident").filter(func(node: Node) -> bool:
		return (node as Accident).cause == cause and not node is CoffeeDose)
	check(left.is_empty(), "no %s accident is hung" % cause)


func _check_all_take_part(causes: Array[StringName]) -> void:
	for cause in causes:
		check(_causes().has(cause), "the %s puzzle still takes part" % cause)


func _remove_node(level: Node, path: NodePath) -> void:
	var node := level.get_node(path)
	node.get_parent().remove_child(node)
	node.free()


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


func _without_handyman(level: Node) -> void:
	var spawner := level.get_node("Staff") as StaffSpawner
	spawner.staff = StaffLists.only(spawner.staff, [Roles.HANDYMAN], false)


func test_without_handyman_no_chair() -> void:
	await _start(func(level: Node) -> void: _without_handyman(level))
	_check_gone(&"office_chair")
	check_equal(_count("ChairAccident"), 0, "no chair can be sabotaged")
	_check_all_take_part([&"computer", &"window", &"copier", &"suds", &"cake", &"coffee"])


## Taking part is decided once, when the level is set up.
func test_handyman_dying_mid_round_keeps_the_chair_puzzle() -> void:
	await _start(func(_level: Node) -> void: pass)
	var chairs := _count("ChairAccident")
	check(chairs > 0, "chairs can be sabotaged")
	var handyman: Person
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.role.repairs_faults:
			handyman = person
	handyman.health.take_damage(INF, &"test")
	await steps(120)
	check(handyman.health.is_dead, "the handyman is dead")
	check(_causes().has(&"office_chair"), "the chair puzzle stays on the clipboard")
	check_equal(_count("ChairAccident"), chairs, "every chair can still be sabotaged")
	check(_causes().size() == 7, "all seven puzzles remain: %s" % [_causes()])


## The workshop has the gas spring, the screwdriver and the lunch box.
func test_without_workshop_no_chair_window_or_cake() -> void:
	await _start(func(level: Node) -> void: _remove_node(level, ^"Floor/Rooms/Workshop"))
	for cause: StringName in [&"office_chair", &"window", &"cake"]:
		_check_gone(cause)
	check_equal(_count("Heating"), 0, "no radiator knobs")
	check_equal(_count("BirthdayEntry"), 0, "no birthday list")
	await steps(10)
	var screwdrivers := get_tree().get_nodes_in_group(ThrownItem.GROUP).filter(func(item: Node) -> bool:
		return (item as ThrownItem).kind == ThrownItem.Kind.SCREWDRIVER \
				and (item as Node3D).global_position.distance_to(WORKSHOP_SCREWDRIVER) < 1.0)
	check(screwdrivers.is_empty(), "the sure screwdriver is not laid out")
	check(not Items.can_be_got(get_tree(), WindowPlan.SCREWDRIVER), "no sure screwdriver to be got")
	_check_all_take_part([&"computer", &"copier", &"suds", &"coffee"])


func test_without_server_room_no_network_puzzles() -> void:
	await _start(func(level: Node) -> void: _remove_node(level, ^"Floor/Rooms/ServerRoom"))
	for cause: StringName in [&"computer", &"copier", &"cake"]:
		_check_gone(cause)
	check(not _level.has_node("PatchPanel"), "no patch panel")
	check_equal(_count("NetworkLabel"), 0, "no network numbers on the desks")
	check_equal(_count("ComputerSabotage"), 0, "no cable to pull")
	check_equal(_count("DeskCup"), 0, "no cups for chosen victims")
	check_equal(_count("TakePanelKey"), 0, "no panel key to take")
	_check_all_take_part([&"office_chair", &"window", &"suds", &"coffee"])


func test_without_supplies_no_puzzles() -> void:
	await _start(func(level: Node) -> void:
		for scene_group: StringName in [&"cleaning_carts", &"key_cabinets", &"wet_floor_signs", &"guard_consoles"]:
			_remove_group(level, scene_group))
	for cause: StringName in [&"coffee", &"copier", &"suds", &"cake"]:
		_check_gone(cause)
	check_equal(_count("SudsBucket"), 0, "no bucket to knock over")
	check(_level.find_child("CleaningWindow", true, false) == null, "no cleaning stop at the window without a bucket")
	check_equal(_count("CoffeeFault") + _count("TakeCup") + _count("DeskCup"), 0, "no fault report or cups at the coffee")
	var asks := get_tree().get_nodes_in_group(Items.SOURCES).filter(func(source: Node) -> bool:
		return source.call(&"provides", CoffeeSabotage.DESCALER) or source.call(&"provides", CakeSabotage.POISON))
	check(asks.is_empty(), "no descaler or rat poison to take")
	_check_all_take_part([&"office_chair", &"computer", &"window"])
