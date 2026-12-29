extends TestCase
## A whole round: dossier, sabotage, accident, assessment.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _round: OfficeRound


func _start() -> void:
	_level = LEVEL.instantiate()
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return _round.assignment.dossier != null, 10.0)


## To the lift and out, as the player would do.
func _leave() -> void:
	var player: Consultant = get_tree().get_first_node_in_group("player")
	check((_level.get_node("LiftExit") as LiftExit).perform(player), "the lift works")
	check(await until(func() -> bool: return _level.get_node("Hud/EndScreen").visible, 5.0), "formulier in beeld")
	Career.level = 1
	Career.money = 0


func _desk_of(profile: StaffProfile) -> Workstation:
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.name == profile.desk:
			for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
				if desk.global_position.distance_to(spot.global_position) < 1.2:
					return desk
	return null


func test_start_of_the_round() -> void:
	await _start()
	check(_round.assignment.dossier != null, "there is a dossier")
	check_equal(get_tree().get_nodes_in_group("staff").size(), 13, "personeel")
	check_equal(get_tree().get_nodes_in_group("workstations").size(), 10, "werkplekken")
	var desks := get_tree().get_nodes_in_group("sabotages").filter(
			func(node: Node) -> bool: return node.get_parent().get_parent() is Workstation)
	check_equal(desks.size(), 20, "two sabotages per workstation")


func test_take_out_target(accident_name := "ChairAccident") -> void:
	await _start()
	var target := _round.assignment.dossier.target
	var desk := _desk_of(target)
	check(desk != null, "the target has a workstation")
	if desk == null:
		return
	var sabotage: Sabotage = desk.get_node(accident_name + "/Sabotage")
	sabotage.perform(get_tree().get_first_node_in_group("player"))
	check(await until(func() -> bool: return _round.assignment.is_target_dead, 400.0), "target falls")
	await steps(60)
	check(not _round.is_over, "the round goes on until he is gone")
	await _leave()


func test_take_out_target_with_the_computer() -> void:
	await test_take_out_target("ComputerAccident")


## Suds before another accident: whoever slips ends up in it.
func _slide_into(furniture: NodePath, accident_name: String) -> void:
	await _start()
	var place: Node3D = _level.get_node(furniture)
	var accident: Accident = place.get_node(accident_name)
	accident.arm()
	var spot := Spot.of_kind(get_tree(), Spot.Kind.WINDOW if accident is WindowAccident else Spot.Kind.COPIER)[0]
	var toward := -spot.global_basis.z
	SudsPuddle.pour(_level, spot.global_position - toward * 2.6, toward)
	await steps(70)
	var person: Person = _round.assignment.dossier.target.person
	person.take_control(self, 15)
	person.sit_at(spot.global_transform.translated(-toward * 4.2 + Vector3.UP * 0.1))
	person.walk_to(spot.global_position)
	var slipped := [false]
	person.slipped.connect(func() -> void: slipped[0] = true)
	await until(func() -> bool: return person.health.is_dead, 12.0)
	check(slipped[0], "slips")
	check(person.health.is_dead, "ends up in the accident")
	check_equal(person.health.last_cause, accident.cause, "juiste oorzaak")


func test_suds_and_window() -> void:
	await _slide_into("Floor/Rooms/OpenOffice/OpenOffice/Shell/LooseWindow", "WindowAccident")


func test_suds_and_copier() -> void:
	await _slide_into("Floor/Rooms/CopyRoom/Furniture/Copier", "CopierAccident")


func _sabotage_of(type: Variant) -> Sabotage:
	for sabotage: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		if is_instance_of(sabotage, type):
			return sabotage
	return null


## The whole puzzle: wrench, gas spring, fire alarm, swap chair, hit.
func test_three_steps_up_to_the_chair() -> void:
	await _start()
	var player: Consultant = get_tree().get_first_node_in_group("player")
	var target := _round.assignment.dossier.target
	var chair: Sabotage = _desk_of(target).get_node("ChairAccident/Sabotage")
	check(not chair.can_be_done_by(player), "without preparation nothing works")

	var steal := _sabotage_of(StealTool)
	check(await until(func() -> bool: return steal.can_perform(), 60.0), "crate is put down somewhere")
	steal.perform(player)
	_sabotage_of(TakeGasSpring).perform(player)
	await steps(5)
	check_equal(_round.plan.done_count(), 2, "two steps on the clipboard")

	for melder: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		if melder is AlarmSabotage:
			melder.perform(player)
			break
	check(await until(func() -> bool: return chair.can_be_done_by(player), 40.0), "open office empties")
	await steps(20)
	chair.perform(player)
	check_equal(_round.plan.done_count(), 3, "plan compleet")
	check(await until(func() -> bool: return _round.is_won, 400.0), "target sits down again")
	check_equal(target.person.health.last_cause, &"office_chair", "by the chair")
	check_equal(_round.earnings() - (_round.vacancies() * OfficeRound.EXTRA_FEE if _round.witnesses().is_empty() else 0),
			OfficeRound.TARGET_FEE + OfficeRound.PLAN_BONUS, "volgens plan")
	await _leave()
	check(not player.is_active(), "player does nothing anymore")
