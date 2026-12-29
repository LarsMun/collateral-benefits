extends TestCase
## Het kopieerapparaat als puzzel op de echte verdieping: sleutel, beveiliging,
## en een printopdracht op naam van wie de speler uitkoos.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _panel: PatchPanel
var _accident: CopierAccident
var _sabotage: Sabotage
var _order: PrintOrder
var _key: TakePanelKey
var _plan: AccidentPlan
var _victim: Person


func _start(index: int = 3) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(30)
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_accident = _level.get_node(CopierPlan.ACCIDENT)
	_sabotage = _accident.get_node("Sabotage")
	_order = _accident.get_node("PrintOrder")
	_key = _level.get_node(TakePanelKey.CABINET).get_node("PanelKey")
	for each in _round.plans:
		if each.cause == &"copier":
			_plan = each
	_victim = _panel.owner_of(_desk(index))


func _desk(index: int) -> Workstation:
	return get_tree().get_nodes_in_group("workstations")[index]


func _note(index: int = 3) -> void:
	(_desk(index).get_node("NetworkLabel") as NetworkLabel).perform(_player)


## Zonder getuigen: hier gaat het om de toetsen, niet om betrapt worden.
func _blind_everyone() -> void:
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED


func _hold_e(sabotage: Sabotage) -> void:
	pocket_pencil(_player, false)
	await steps(5)
	check_equal(_player.pencil.prompt, Texts.one(sabotage.label), "prompt")
	var is_done := [false]
	sabotage.performed.connect(func() -> void: is_done[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("interact")
	check(await until(func() -> bool: return is_done[0], 5.0), "%s gelukt" % sabotage.label)
	Input.action_release("interact")
	await steps(5)
	pocket_pencil(_player)


func _stand_at(place: Node3D, offset: Vector3) -> void:
	var at := place.to_global(offset)
	var free := NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, at)
	_player.global_position = Vector3(free.x, 0.05, free.z)


## Wie er toevallig heen liep, doet er hier niet toe.
func _clear_spot() -> void:
	_accident.is_in_use() # zoekt de plek op
	_accident.spot.occupant = null


func _is_free() -> bool:
	return _order.owner_on_way == null and _accident._reserved_for == null and _accident._near_misses_left == 1 \
			and not _order._visit.is_active()


func test_hele_keten_met_de_toets() -> void:
	for index: int in [3, 9]:
		await _start(index)
		_blind_everyone()
		check_equal(_plan.steps.size(), 3, "drie stappen")
		_stand_at(_key, Vector3(0, 0, 0.7))
		await _hold_e(_key)
		check(Items.of(_player).has(TakePanelKey.ITEM), "sleutel op zak")
		var copier: Node3D = _accident.get_parent()
		await until(func() -> bool: return _accident._user() == null, 20.0)
		_stand_at(copier, Vector3(-1.9, 0, 0.4))
		await _hold_e(_sabotage)
		check_equal(_accident.phase, Accident.Phase.ARMED, "beveiliging eraf")
		_note(index)
		await until(func() -> bool: return _order.blocked_reason(_player).is_empty(), 30.0)
		_stand_at(copier, Vector3(0.6, 0, 1.3))
		await _hold_e(_order)
		check_equal(_order.owner_on_way, _victim, "de eigenaar van het nummer")
		await steps(15)
		check(_plan.is_complete(), "plan compleet")
		check(not _order.can_perform(), "één opdracht tegelijk")
		_player.global_position = Vector3(0, 0.05, 2.4)
		check(await until(func() -> bool: return _victim.health.is_dead, 60.0), "raak bij %d" % index)
		check_equal(_victim.health.last_cause, &"copier", "door het apparaat")
		check(not _victim.was_attacked(), "een ongeval")
		var dead := get_tree().get_nodes_in_group("staff").filter(func(person: Person) -> bool: return person.health.is_dead)
		check_equal(dead, [_victim], "en niemand anders")
		await steps(30)
		check(_order.owner_on_way == null and _accident._reserved_for == null, "opgeruimd")
		check(not _order.can_perform(), "kapot is kapot")


func test_verkeerde_volgorde_geeft_een_reden() -> void:
	await _start()
	check_equal(_sabotage.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"panel_key")}), "eerst de sleutel")
	check(not _sabotage.can_be_done_by(_player), "zonder sleutel kan niet")
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_NO_NUMBER"), "zonder nummer")
	_note()
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_GUARD_ON"), "beveiliging staat nog aan")
	check(not _order.perform(_player) and not _order.has_sent, "er gaat niets de deur uit")
	_key.perform(_player)
	check(_sabotage.can_be_done_by(_player), "met sleutel wel")
	_sabotage.perform(_player)
	check(Items.of(_player).has(&"panel_key"), "de sleutel blijft")
	_victim.health.take_damage(INF, &"test")
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(_panel.noted)}), "daar werkt niemand meer")
	_note(5)
	var other: Person = _panel.owner_of(_desk(6))
	_clear_spot()
	_accident.spot.claim(other)
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_COPIER_BUSY"), "even wachten")
	_accident.spot.release(other)
	check(_order.can_be_done_by(_player), "nieuw nummer, nieuwe kans")


## Onderweg weggeroepen door het brandalarm: hij komt daarna alsnog.
func test_brandalarm_onderweg() -> void:
	await _start()
	_note()
	_key.perform(_player)
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "verstuurd")
	await steps(60)
	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	await steps(300)
	check(not _victim.health.is_dead, "brand gaat voor")
	check(await until(func() -> bool: return _victim.health.is_dead, 120.0), "daarna haalt hij hem alsnog op")
	check_equal(_victim.health.last_cause, &"copier", "door het apparaat")


func test_mislukt_dan_opnieuw() -> void:
	await _start()
	_note()
	_key.perform(_player)
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "verstuurd")
	var speed: float = Routine.of(_victim)._base_speed
	# Onderweg buiten westen: de opdracht vervalt.
	await steps(60)
	_victim.knock_out(4.0)
	await steps(200)
	check(_is_free(), "alles weer vrij")
	check(await until(func() -> bool: return not _victim.is_unconscious() and is_equal_approx(_victim.walk_speed, speed), 10.0), "gewoon tempo")
	_clear_spot()
	check(_order.perform(_player), "opnieuw sturen kan")
	# Hij staat er al bijna, en dan zet iemand de beveiliging weer aan.
	_sabotage.restore()
	check(await until(func() -> bool: return _order.owner_on_way == null, 60.0), "hij haalt hem op en gaat")
	await steps(300)
	check(not _victim.health.is_dead and _is_free(), "er is niets gebeurd")
	check(_sabotage.can_be_done_by(_player), "beveiliging kan er weer af")
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "derde keer")
	check(await until(func() -> bool: return _victim.health.is_dead, 60.0), "raak")


func test_sleutel_komt_terug() -> void:
	await _start()
	_key.perform(_player)
	check(not _key.can_perform(), "weg is weg")
	await steps(90)
	check(not _key.can_perform(), "zolang hij hem heeft")
	Items.of(_player).remove(TakePanelKey.ITEM)
	await steps(90)
	check(_key.can_perform() and _key._model.visible, "er hangt een reserve")


func test_sleutel_pakken_kan_gezien_worden() -> void:
	await _start()
	check(not _key.is_innocent(), "die is van de bewaking")
	check(_order.is_innocent(), "printen mag iedereen")


func test_teksten() -> void:
	for key: String in ["KEY", "GUARD", "PRINT"]:
		check_equal(Texts.count("PLAN_COPIER_%s_HINT" % key), 3, "drie hints per stap")
		for part: String in ["NOTE", "COMMENT"]:
			check(Texts.has("PLAN_COPIER_%s_%s" % [key, part]), key + part)
	for key: String in ["PRINT_LINE", "PRINT_JAM_LINE", "PRINT_FINE", "COPIER_PRINT_JAM"]:
		check(Texts.count(key) >= 2, key)
