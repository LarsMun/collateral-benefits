extends TestCase
## De koffieautomaat als puzzel: ontkalker, klepje, bijvullen, en een kopje naar
## het bureau van wie de speler kiest.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _panel: PatchPanel
var _coffee: CoffeeAccident
var _fault: CoffeeFault
var _take: TakeSupply
var _fill: CoffeeSabotage
var _pour: CupSabotage
var _take_cup: TakeCup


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
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)
	# Uit het zicht: hier gaat het niet om betrapt worden.
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_coffee = _level.get_node(CoffeePlan.COFFEE)
	_fault = _coffee.get_parent().get_node("CoffeeFault")
	_take = _level.get_node(CoffeePlan.CART).get_node("TakeDescaler")
	_fill = _coffee.get_node("DescaleSabotage")
	_pour = _coffee.get_node("CupSabotage")
	_take_cup = _coffee.get_node("TakeCup")


func _plan() -> AccidentPlan:
	for each in _round.plans:
		if each.cause == &"coffee":
			return each
	return null


func _blind_everyone() -> void:
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED


func _desk(index: int) -> Workstation:
	return get_tree().get_nodes_in_group("workstations")[index]


## Zet de speler op het dichtstbijzijnde looppunt en drukt E in tot het gelukt is.
func _use(target: Sabotage, from: Vector3) -> bool:
	var map := _player.get_world_3d().navigation_map
	var place := NavigationServer3D.map_get_closest_point(map, from)
	_player.global_position = Vector3(place.x, 0.05, place.z)
	pocket_pencil(_player, false)
	await steps(6)
	check(_player.pencil.prompt.begins_with(Texts.one(target.label)), "prompt bij %s: %s" % [target.name, _player.pencil.prompt])
	var hit := [false]
	target.performed.connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("interact")
	await until(func() -> bool: return hit[0], 4.0)
	Input.action_release("interact")
	await steps(30)
	pocket_pencil(_player)
	return hit[0]


func _handyman() -> Person:
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.job == StaffProfile.Job.HANDYMAN:
			return person
	return null


## Voor de automaat, `side` naar rechts.
func _before(target: Node3D, side: float) -> Vector3:
	return target.global_position + _coffee.global_basis * Vector3(side, 0, 0.7)


## Niemand anders komt koffie halen: alleen het kopje op het bureau telt.
func _close_canteen() -> void:
	_coffee.spot.claim(_handyman())


func _prepare() -> void:
	Items.of(_player).add(&"descaler")
	_coffee.open_flap()
	check(_fill.perform(_player), "gevuld")


func test_hele_keten_tot_op_het_bureau() -> void:
	await _start()
	_blind_everyone()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "drie stappen")
	check(not (_coffee.get_node("Can") as Node3D).visible, "geen jerrycan voor het grijpen")
	check_equal(_fill.blocked_reason(_player), Texts.one("BLOCKED_FLAP"), "klepje dicht")
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "gewone koffie")
	check(await _use(_take, _take.global_position + Vector3(0.1, 0, -0.8)), "ontkalker gepakt")
	check_equal(plan.done_count(), 1, "stap 1")
	check(await _use(_fault, _before(_fault, 0.0)), "storing gemeld")
	check(not _coffee.is_flap_open, "melden is nog niet open")
	_player.global_position = Vector3(0, 0.05, 2.4)
	check(await until(func() -> bool: return _coffee.is_flap_open, 60.0), "de klusjesman maakt hem open")
	check(Reach.flat_distance(_handyman().global_position, _fault.global_position) < 2.0, "en staat erbij")
	check(await until(func() -> bool: return not _fault.is_in_group(FaultReport.GROUP), 40.0), "hij gaat weer")
	await steps(15)
	check(_coffee.is_flap_open and plan.done_count() == 2, "en laat het klepje open")
	check(_coffee.spot.occupant != _handyman(), "de automaat is weer vrij")
	check(await _use(_fill, _before(_fill, -0.2)), "bijgevuld")
	check(plan.is_complete(), "plan compleet")
	check(not Items.of(_player).has(&"descaler") and _coffee.phase == Accident.Phase.ARMED, "op scherp")
	_close_canteen()
	check(await _use(_pour, _before(_pour, 0.2)), "kopje getapt")
	check(await _use(_take_cup, _before(_pour, 0.2)), "kopje mee")
	check(Items.of(_player).has(&"coffee_cup") and _pour.can_be_done_by(_player), "er kan een nieuw kopje")
	var desk := _desk(6)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	check(await _use(cup, desk.to_global(Vector3(-0.6, 0, 1.3))), "kopje op het bureau")
	check(not Items.of(_player).has(&"coffee_cup"), "uit zijn zak")
	_player.global_position = Vector3(0, 0.05, 2.4)
	check(await until(func() -> bool: return _coffee.has_served(victim), 150.0), "de eigenaar drinkt het op")
	check(await until(func() -> bool: return victim.health.is_dead, 25.0), "en dat was het")
	check_equal(victim.health.last_cause, &"coffee", "door de koffie")
	check(not victim.was_attacked(), "een ongeval")
	check_equal(_coffee._served, [victim] as Array[Person], "en verder niemand")
	check_equal(cup.stage, DeskCup.Stage.EMPTY, "kopje is weg")


func test_zonder_klusjesman() -> void:
	for is_dead: bool in [true, false]:
		await _start()
		_player.global_position = _before(_fault, 0.0)
		if is_dead:
			_handyman().health.take_damage(INF, &"test")
			check(_fault.perform(_player), "melden kan")
		else: # onderweg uitgeschakeld
			check(_fault.perform(_player), "melden kan")
			await steps(60)
			_handyman().knock_out(200.0)
		check(await until(func() -> bool: return _coffee.is_flap_open, 12.0), "dan doet de automaat het zelf")
		check(not _fault.is_in_group(FaultReport.GROUP), "melding gesloten")


func test_verkeerde_volgorde_en_opnieuw() -> void:
	await _start()
	check(not _take.is_innocent() and not _fill.is_innocent(), "gezien worden telt")
	_coffee.open_flap()
	check_equal(_fill.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"descaler")}), "wel open, geen middel")
	check(not _fault.can_perform(), "storing is al verholpen")
	_take.perform(_player)
	check(_fill.can_be_done_by(_player), "nu wel")
	_fill.perform(_player)
	await steps(90)
	check(not _take.is_done, "er staat weer een nieuwe jerrycan")
	_fill.restore()
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "weer gewone koffie")
	_take.perform(_player)
	check(_fill.can_be_done_by(_player), "kan opnieuw")


func test_kopje_terugpakken_en_dode_eigenaar() -> void:
	await _start()
	_prepare()
	_close_canteen()
	_pour.perform(_player)
	check(_take_cup.perform(_player), "mee")
	_pour.perform(_player)
	check_equal(_take_cup.blocked_reason(_player), Texts.one("BLOCKED_ONE_CUP"), "een tegelijk")
	var desk := _desk(3)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	victim.take_control(self, 30) # hij heeft het even druk
	check(cup.perform(_player), "neergezet")
	await steps(300)
	check(not _coffee.has_served(victim), "drinkt niet als iets anders hem bezighoudt")
	check(cup.perform(_player) and Items.of(_player).has(&"coffee_cup"), "en weer mee")
	victim.release_control(self)
	victim.health.take_damage(INF, &"test")
	check_equal(cup.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(desk)}), "daar drinkt niemand meer")
	check(not cup.perform(_player) and Items.of(_player).has(&"coffee_cup"), "kopje blijft in zijn zak")
	check((_desk(4).get_node("DeskCup") as DeskCup).can_be_done_by(_player), "een ander bureau kan wel")


## Wie voor de slok wordt weggeroepen, laat het kopje staan en komt terug.
func test_gestoord_voor_de_slok() -> void:
	await _start()
	_prepare()
	_close_canteen()
	var desk := _desk(3)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	Items.of(_player).add(&"coffee_cup")
	cup.perform(_player)
	check(await until(func() -> bool: return cup.stage == DeskCup.Stage.DRINKING, 150.0), "hij pakt het")
	await steps(30)
	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	check(await until(func() -> bool: return cup.stage == DeskCup.Stage.WAITING, 10.0), "alarm: kopje blijft staan")
	check(not victim.health.is_dead, "niets gedronken")
	check(await until(func() -> bool: return victim.health.is_dead, 250.0), "later alsnog")
	check_equal(victim.health.last_cause, &"coffee", "door de koffie")


func test_voorraad_en_kopje_bij_de_automaat() -> void:
	await _start()
	_prepare()
	_close_canteen()
	for i in 3:
		check_equal(_coffee.phase, Accident.Phase.ARMED, "kopje %d" % (i + 1))
		check(_pour.perform(_player), "tappen")
		_take_cup.perform(_player)
		Items.of(_player).remove(&"coffee_cup")
	check_equal(_coffee.phase, Accident.Phase.DONE, "na drie kopjes leeg")
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "er komt niets meer")


## Zonder ingreep blijft koffie gewoon koffie.
func test_gewone_koffie_blijft_gewoon() -> void:
	await _start()
	await steps(90 * 60)
	check(_coffee._served.is_empty(), "niemand kreeg iets binnen")
	check(not _coffee.is_flap_open, "klepje dicht")
