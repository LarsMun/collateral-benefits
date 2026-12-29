extends TestCase
## De computer als puzzel: nummer, loskoppelen, kabel strippen, zelf inpluggen.

const LEVEL := preload("res://office/play_office.tscn")
const LAST_DESK := 0
const FIRST_DESK := 9
## Zoals Consultant loopt.
const WALK := 1.8

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _panel: PatchPanel
var _desk: Workstation
var _accident: ComputerAccident
var _sabotage: ComputerSabotage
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
	# Uit het zicht: hier gaat het niet om betrapt worden.
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_desk = get_tree().get_nodes_in_group("workstations")[index]
	_accident = _desk.get_node("ComputerAccident")
	_sabotage = _accident.get_node("Sabotage")
	_victim = _panel.owner_of(_desk)


func _unplug() -> void:
	(_desk.get_node("NetworkLabel") as NetworkLabel).perform(_player)
	check(_panel.perform(_player), "losgekoppeld")


func _plan() -> AccidentPlan:
	for each in _round.plans:
		if each.cause == &"computer":
			return each
	return null


func _screen_on() -> bool:
	return (_desk.get_node("Computer/Screen") as Node3D).visible


func _is_normal() -> bool:
	return _panel.offline == null and _panel.victim == null and _accident.is_powered and _screen_on()


func test_hele_keten() -> void:
	await _start()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "drie stappen")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_LIVE"), "eerst staat hij onder stroom")
	check(not _sabotage.can_be_done_by(_player), "strippen zonder loskoppelen kan niet")
	_unplug()
	check(not _screen_on(), "scherm uit")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_OCCUPIED"), "hij zit er nog")
	check(await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0), "hij staat op")
	await steps(15)
	check_equal(plan.done_count(), 2, "twee stappen")
	var colleagues := not ChairSabotage.is_deserted(_desk)
	check(colleagues, "er zijn nog collega's, en dat mag")
	_sabotage.perform(_player)
	await steps(15)
	check(plan.is_complete(), "plan compleet")
	var activities: Array[StringName] = []
	Routine.of(_victim).activity_changed.connect(func(id: StringName) -> void: activities.append(id))
	var room := OfficeRoom.at(get_tree(), PatchPanel.STAND)
	check(await until(func() -> bool: return room.contains(_victim.global_position), 40.0), "loopt naar de serverruimte")
	check(await until(func() -> bool: return _victim.is_seated, 60.0), "gaat weer zitten")
	check(not _accident.is_powered and _accident.phase == Accident.Phase.ARMED, "nog zonder stroom gebeurt er niets")
	check(await until(func() -> bool: return _accident.is_powered, 3.0), "plugt zichzelf in")
	check(_screen_on() and not _victim.health.is_dead, "scherm weer aan")
	check(activities.all(func(id: StringName) -> bool: return id == &""), "zonder omweg (%s)" % [activities])
	check(await until(func() -> bool: return _victim.health.is_dead, 14.0), "en dan gaat het mis")
	check_equal(_victim.health.last_cause, &"computer", "door de computer")
	check(not _victim.was_attacked(), "een ongeval")
	await steps(200)
	check(_is_normal() or _accident.phase == Accident.Phase.DONE, "alles is opgeruimd")
	check(_panel.offline == null, "het schakelbord is weer vrij")


## Met de E-toets, vanaf de kant van de stoel: de stoel mag niet in de weg zitten.
func test_strippen_met_de_toets() -> void:
	await _start()
	pocket_pencil(_player, false)
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	_unplug()
	await steps(150)
	_player.global_position = _desk.to_global(Vector3(0.5, 0.05, 1.15))
	await steps(5)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_COMPUTER"), "de kabel is aan de beurt")
	Input.action_press("interact")
	check(await until(func() -> bool: return _sabotage.is_done, 4.0), "gestript")
	Input.action_release("interact")


func test_te_laat_dan_opnieuw() -> void:
	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel.offline == null, 80.0), "hij is terug")
	check(_is_normal(), "alles weer normaal")
	check(_victim.is_seated and Routine.of(_victim).activity == Routine.WORK, "en aan het werk")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_LIVE"), "te laat")
	await steps(300)
	check(not _victim.health.is_dead, "er is niets gebeurd")
	check(_panel.can_be_done_by(_player), "opnieuw proberen kan")
	_unplug()
	check(await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0), "en dan lukt het alsnog")


## Weg van het schakelbord naar het bureau, zoals de speler hem loopt.
func _route_length() -> float:
	var map := stage.get_viewport().find_world_3d().navigation_map
	var from := NavigationServer3D.map_get_closest_point(map, PatchPanel.STAND)
	var path := NavigationServer3D.map_get_path(map, from, _desk.to_global(Vector3(0.9, 0, 0.9)), true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	return length


func test_tijd_is_krap_maar_haalbaar() -> void:
	for index: int in [LAST_DESK, FIRST_DESK]:
		for starts_near: bool in [false, true]:
			await _start(index)
			var length := _route_length()
			var needed := length / (WALK * Consultant.HURRY) + _sabotage.work_time
			if starts_near: # het ergste geval: hij liep er al
				_victim.take_control(self, 5)
				_victim.stand_up()
				await steps(60)
				_victim.global_position = _victim.nearest_walkable(PatchPanel.STAND)
				await steps(3)
			_unplug()
			await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0)
			var window := [0.0]
			check(await until(func() -> bool:
				window[0] += 1.0 / Engine.physics_ticks_per_second
				return not _sabotage.can_be_done_by(_player), 90.0), "hij komt terug")
			var text := "bureau %d, %.0f m, dichtbij %s: vrij %.1f s, snel %.1f s, wandelen %.1f s" \
					% [index + 1, length, starts_near, window[0], needed, length / WALK + _sabotage.work_time]
			print("        ", text)
			check(window[0] > needed + 6.0, "haalbaar: " + text)
			check(window[0] < needed + 36.0, "niet te ruim: " + text)


func test_onderweg_dood_of_buiten_westen() -> void:
	await _start()
	_unplug()
	await steps(240)
	_victim.health.take_damage(INF, &"pencil")
	check(await until(_is_normal, 3.0), "dood op de heenweg")

	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "op de terugweg")
	var speed: float = _panel._return._normal_speed
	await steps(60)
	_victim.knock_out(4.0)
	await steps(120)
	check(not _accident.is_powered, "wacht tot hij bijkomt")
	check(await until(_is_normal, 60.0), "daarna plugt hij in")
	check(is_equal_approx(_victim.walk_speed, speed), "gewone tempo terug")

	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "op de terugweg")
	await steps(60)
	_victim.health.take_damage(INF, &"pencil")
	check(await until(_is_normal, 3.0), "dood op de terugweg")


func test_brandalarm_en_taart_breken_niets() -> void:
	await _start()
	_unplug()
	await steps(300)
	check(not Routine.of(_victim).invite(_victim.global_position, 0.0), "geen taart onderweg")
	for melder: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		if melder is AlarmSabotage:
			melder.perform(_player)
			break
	check(await until(func() -> bool: return _victim.controller is Gathering and _victim.controller != _panel._visit, 5.0), "alarm gaat voor")
	check(await until(_is_normal, 180.0), "daarna komt het vanzelf goed")
	check(not _victim.health.is_dead, "hij leeft nog")


func test_kapotte_werkplek_onderweg() -> void:
	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "op de terugweg")
	_desk.get_node("Chair").add_to_group("broken")
	check(await until(_is_normal, 3.0), "dan maar niet")
	check(_victim.controller is Routine or _victim.controller == null, "terug naar zijn dagritme")
