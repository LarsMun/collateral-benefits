extends TestCase
## Het zeepsop als puzzel: emmer mee, bord weg, en dan haast. Op de echte
## verdieping, plus de regels voor wie rent en wie een bord ziet.

const LEVEL := preload("res://office/play_office.tscn")
const PERSON := preload("res://people/person.tscn")
const PUDDLE := preload("res://office/accidents/suds/suds_puddle.tscn")

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _suds: SudsBucket
var _tip: Sabotage
var _take: TakeBucket
var _pour: PourSuds
var _board: FloorSign
var _alarm: FireAlarm
var _plan: AccidentPlan


func _start(staff_seed: int = 11) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(30)
	# Hier gaat het niet om betrapt worden.
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)
	_suds = _level.get_node(SudsPlan.BUCKET)
	_tip = _suds.get_node("Sabotage")
	_take = _suds.get_node("Take")
	_pour = _suds.get_node("Pour")
	_board = _suds.board
	_alarm = get_tree().get_first_node_in_group("fire_alarm")
	for each in _round.plans:
		if each.cause == &"suds":
			_plan = each


## Een punt op de gangroute van de kantoortuin naar de liften, en de looprichting.
func _on_route() -> Transform3D:
	var map := _level.get_world_3d().navigation_map
	var desk: Node3D = get_tree().get_nodes_in_group("workstations")[2]
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, desk.global_position + Vector3(0, 0, 1.2)),
			_alarm.assembly_point(), true)
	for i in range(path.size() - 1, 0, -1):
		var ahead := path[i] - path[i - 1]
		var count := int(ahead.length() / 0.5)
		for j in range(count, 0, -1):
			var point := path[i - 1] + ahead * j / count
			if OfficeRoom.at(get_tree(), point) == null and Reach.flat_distance(point, _alarm.assembly_point()) > 5.5:
				return Transform3D(Basis.looking_at(Vector3(ahead.x, 0, ahead.z)), Vector3(point.x, 0.05, point.z))
	check(false, "geen gang op de route")
	return Transform3D.IDENTITY


func _hold_e(sabotage: Sabotage) -> void:
	pocket_pencil(_player, false)
	await steps(5)
	check_equal(_player.pencil.prompt, Texts.one(sabotage.label), "prompt")
	var is_done := [false]
	sabotage.performed.connect(func() -> void: is_done[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("interact")
	check(await until(func() -> bool: return is_done[0], 5.0), "%s gelukt" % sabotage.label)
	Input.action_release("interact")
	await steps(3)
	pocket_pencil(_player)


func _step_aside() -> void:
	_player.global_position = Vector3(4.2, 0.05, 1.2)


func _dead() -> Array:
	return get_tree().get_nodes_in_group("staff").filter(func(person: Person) -> bool: return person.health.is_dead)


## Pakt de emmer en giet hem uit midden op de gangroute.
func _spill_on_route() -> void:
	var route := _on_route()
	check(_take.perform(_player), "emmer mee")
	_player.global_transform = route.translated(route.basis.z * 1.8)
	await steps(3)
	check(_pour.perform(_player), "uitgegoten")
	check(Reach.flat_distance(_suds.puddle.global_position, route.origin) < 1.2, "ligt op de route")
	_step_aside()


func test_hele_keten() -> void:
	for staff_seed: int in [11, 7]:
		await _start(staff_seed)
		check_equal(_plan.steps.size(), 3, "drie stappen")
		check(_board != null, "er is een bord")
		await _spill_on_route()
		await steps(15)
		check(_plan.step(SudsPlan.SPILL).is_done and _plan.done_count() == 1, "stap 1")
		check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "de schoonmaker zet het bord erbij")
		check_equal(_board.carrier, null, "bord staat")
		check(_dead().is_empty(), "wie er liep, leeft nog")
		_player.global_position = _board.global_position * Vector3(1, 0, 1) + Vector3(0.0, 0.05, 0.0)
		await _hold_e(_board)
		check(not _suds.puddle.is_marked(), "bord weg")
		_step_aside()
		await steps(15)
		check(_plan.done_count() == 2 or _plan.is_complete(), "stap 2")
		_alarm.ring()
		check(await until(func() -> bool: return not _dead().is_empty(), 25.0), "iemand haalt de lift niet")
		check(_plan.is_complete(), "plan compleet")
		await steps(600)
		var dead := _dead()
		for person: Person in dead:
			check_equal(person.health.last_cause, &"suds", "door het sop")
			check(not person.was_attacked(), "een ongeval")
		check_equal(dead.size(), 1, "één dode per plas, seed %d" % staff_seed)


## Met de E-toets: pakken bij het oor, uitgieten waar niets anders te doen is.
func test_pakken_en_uitgieten_met_de_toets() -> void:
	await _start()
	_player.global_position = _take.to_global(Vector3(0.75, 0, 0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
	await until(func() -> bool: return _suds.state == SudsBucket.State.FULL and not _suds.is_pulled(), 5.0)
	_player.global_position = _take.to_global(Vector3(0.55, 0, 0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
	await _hold_e(_take)
	check(Items.of(_player).has(SudsBucket.ITEM), "emmer op zak")
	check(not _tip.can_perform() and not _take.can_perform(), "er is er maar één")
	await steps(200)
	check(_suds.chore == SudsBucket.Chore.NONE, "de schoonmaker haalt hem niet terug")
	var route := _on_route()
	_player.global_transform = route.translated(route.basis.z * 1.5)
	await steps(5)
	check(Reach.flat_distance(_suds._bucket.global_position, _player.global_position) < 1.0, "hangt aan zijn hand")
	await _hold_e(_pour)
	check(not Items.of(_player).has(SudsBucket.ITEM), "leeg")
	check(is_instance_valid(_suds.puddle), "er ligt sop")


func test_verkeerde_volgorde() -> void:
	await _start()
	check(not _pour.can_perform(), "zonder emmer valt er niets uit te gieten")
	# Alarm met het bord erbij: iedereen loopt voorzichtig en niemand valt.
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "bord staat")
	_alarm.ring()
	var slips := [0]
	_suds.puddle.person_slipped.connect(func(_who: Person) -> void: slips[0] += 1)
	await steps(60 * 25)
	check_equal(slips[0], 0, "niemand glijdt uit")
	check(_dead().is_empty(), "en iedereen leeft")
	check(not _plan.is_complete(), "geen plan")
	# De poging is mislukt. Daarna is alles er weer, en kan het opnieuw.
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 150.0), "emmer weer vol")
	check(_board.is_at_home(), "bord terug")
	check(_take.can_perform() and _board.can_perform(), "opnieuw kan")
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "bord staat weer")


## Het bord vooraf wegnemen kan ook. Dan dweilt hij eerder.
func test_bord_vooraf_weg() -> void:
	await _start()
	check(_board.perform(_player), "bord weg")
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.chore == SudsBucket.Chore.MOP, 70.0), "zonder bord dweilt hij gewoon")
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 60.0), "en vult")
	check(_board.is_at_home(), "er is een nieuw bord")


func test_zonder_schoonmaker_komt_de_emmer_terug() -> void:
	await _start()
	_suds.cleaner.health.take_damage(INF, &"test")
	_tip.perform(_player)
	_player.global_position = Vector3(14, 0.05, 3)
	_suds.puddle.wipe(1.0)
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 40.0), "nieuwe emmer")
	check(_take.can_perform() and _tip.can_perform(), "bruikbaar")


func test_schoonmaker_sterft_met_het_bord() -> void:
	await _start()
	await _spill_on_route()
	check(await until(func() -> bool: return _board.carrier != null, 40.0), "hij draagt het")
	_suds.cleaner.health.take_damage(INF, &"test")
	await steps(3)
	check(_board.is_standing(), "het blijft staan waar hij viel")


# --- Regels, zonder verdieping ---

func _run_into(speed: float, with_sign: bool) -> Person:
	for child in stage.get_children():
		child.free()
	add_floor()
	var puddle: SudsPuddle = PUDDLE.instantiate()
	puddle.flow_time = 0.0
	stage.add_child(puddle)
	if with_sign:
		var model: Node3D = load("res://office/furniture/wet_floor_sign.tscn").instantiate()
		model.position = Vector3(0, 0, 1.4)
		stage.add_child(model)
		model.add_child(FloorSign.new())
	var person: Person = PERSON.instantiate()
	person.position = Vector3(4, 0, 0)
	person.walk_speed = speed
	stage.add_child(person)
	person.walk_to(Vector3(-4, 0, 0))
	await until(func() -> bool: return person.health.is_dead or person.global_position.x < -3.4, 20.0)
	return person


func test_rennen_is_dodelijk_lopen_niet() -> void:
	check((await _run_into(2.7, false)).health.is_dead, "rennend is het raak")
	var walker := await _run_into(2.3, false)
	check(not walker.health.is_dead and walker.global_position.x < -3.0, "haast alleen is niet genoeg")
	for speed: float in [1.6, 2.7]:
		var careful := await _run_into(speed, true)
		check(not careful.health.is_dead and careful.look.action != CharacterLook.Action.SLIP, "met bord niets aan de hand")
		check(careful.global_position.x < -3.0, "en hij komt er gewoon")


func test_alarm_is_altijd_rennen() -> void:
	check(FireAlarm.WALK_SPEED * 0.93 > SudsPuddle.RUN_PACE, "ook de langzaamste rent")
	check(PatchPanel.PACE * 1.07 < SudsPuddle.RUN_PACE, "wie zijn netwerk zoekt niet")


func test_teksten() -> void:
	for key: String in ["SPILL", "SIGN", "RUSH"]:
		check_equal(Texts.count("PLAN_SUDS_%s_HINT" % key), 3, "drie hints per stap")
		for part: String in ["NOTE", "COMMENT"]:
			check(Texts.has("PLAN_SUDS_%s_%s" % [key, part]), key + part)
	for key: String in ["SIGN_PLACED", "SIGN_MISSING", "SUDS_SLIP", "REPORT_SUDS"]:
		check(Texts.count(key) >= 2, key)
	check(Texts.has("METHOD_SUDS"), "naam op het formulier")
