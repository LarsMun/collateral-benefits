extends TestCase
## Een hele ronde: dossier, sabotage, ongeval, beoordeling.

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


func _desk_of(profile: StaffProfile) -> Workstation:
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.name == profile.desk:
			for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
				if desk.global_position.distance_to(spot.global_position) < 1.2:
					return desk
	return null


func test_begin_van_de_ronde() -> void:
	await _start()
	check(_round.assignment.dossier != null, "er is een dossier")
	check_equal(get_tree().get_nodes_in_group("staff").size(), 12, "personeel")
	check_equal(get_tree().get_nodes_in_group("workstations").size(), 10, "werkplekken")
	check_equal(get_tree().get_nodes_in_group("sabotages").size(), 20, "twee sabotages per werkplek")


func test_doelwit_uitschakelen(accident_name := "ChairAccident") -> void:
	await _start()
	var target := _round.assignment.dossier.target
	var desk := _desk_of(target)
	check(desk != null, "het doelwit heeft een werkplek")
	if desk == null:
		return
	var sabotage: Sabotage = desk.get_node(accident_name + "/Sabotage")
	sabotage.perform(get_tree().get_first_node_in_group("player"))
	check(await until(func() -> bool: return _round.assignment.is_target_dead, 400.0), "doelwit valt")
	check(await until(func() -> bool: return _round.is_over, 15.0), "ronde sluit af")
	check(_level.get_node("Hud/EndScreen").visible, "beoordeling in beeld")


func test_doelwit_uitschakelen_met_de_computer() -> void:
	await test_doelwit_uitschakelen("ComputerAccident")
