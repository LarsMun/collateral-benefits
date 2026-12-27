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
	var desks := get_tree().get_nodes_in_group("sabotages").filter(
			func(node: Node) -> bool: return node.get_parent().get_parent() is Workstation)
	check_equal(desks.size(), 20, "twee sabotages per werkplek")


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


## Zeepsop voor een ander ongeval: wie uitglijdt, belandt erin.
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
	check(slipped[0], "glijdt uit")
	check(person.health.is_dead, "belandt in het ongeval")
	check_equal(person.health.last_cause, accident.cause, "juiste oorzaak")


func test_zeepsop_en_raam() -> void:
	await _slide_into("Floor/Rooms/Kantoortuin/OpenOffice/Shell/LooseWindow", "WindowAccident")


func test_zeepsop_en_kopieerapparaat() -> void:
	await _slide_into("Floor/Rooms/Kopieerruimte/Furniture/Copier", "CopierAccident")
