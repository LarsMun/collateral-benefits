extends TestCase
## De taart als puzzel: middel uit de werkplaats, verjaardag bij de bewaking, taart.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _panel: PatchPanel
var _treat: TreatBreak
var _entry: BirthdayEntry
var _take: TakeSupply
var _accident: CakeAccident
var _sabotage: CakeSabotage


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
	_treat = get_tree().get_first_node_in_group("treat_break")
	_entry = _level.get_node(BirthdayEntry.CONSOLE).get_node("BirthdayEntry")
	_take = _level.get_node(CakePlan.CRATE).get_node("TakeRatPoison")
	_sabotage = _level.get_node(CakePlan.SABOTAGE)
	_accident = _sabotage.get_parent()


func _plan() -> AccidentPlan:
	for each in _round.plans:
		if each.cause == &"cake":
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


func _empty_canteen() -> void:
	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	check(await until(func() -> bool: return ChairSabotage.is_deserted(_sabotage), 25.0), "kantine leeg")


func test_hele_keten_met_de_toets() -> void:
	await _start()
	_blind_everyone()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "drie stappen")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"rat_poison")}), "zonder middel")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_NO_NUMBER"), "zonder nummer")
	check(not _entry.perform(_player), "en dus geen verjaardag")
	check(await _use(_take, _take.global_position + Vector3(-0.8, 0, 0.2)), "blik gepakt")
	check(Items.of(_player).has(&"rat_poison") and not _take.model.visible, "in zijn zak")
	check_equal(plan.done_count(), 1, "stap 1")
	await _empty_canteen()
	check(await _use(_sabotage, _accident.global_position + Vector3(0, 0, 1.2)), "taart bewerkt")
	check(not Items.of(_player).has(&"rat_poison"), "blik is op")
	check_equal(plan.done_count(), 2, "stap 3 mag voor stap 2")
	var desk := _desk(4)
	var victim := _panel.owner_of(desk)
	(desk.get_node("NetworkLabel") as NetworkLabel).perform(_player)
	var planned := _treat._next
	check(await _use(_entry, _entry.global_position + Vector3(0, 0, 1.0)), "verjaardag ingevoerd")
	check(plan.is_complete(), "plan compleet")
	check(_treat._next <= planned and _treat._next <= _treat._clock + TreatBreak.BIRTHDAY_LEAD, "taart komt eerder")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_BIRTHDAY"), "niet twee keer")
	_player.global_position = Vector3(0, 0.05, 2.4)
	var first_eater: Array[Person] = []
	_treat.bitten.connect(func(eaters: Array[Person]) -> void:
		if first_eater.is_empty():
			first_eater.append_array(eaters))
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.CHEERING, 150.0), "ze komen")
	check(_treat.attending().has(victim), "met de jarige erbij")
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 30.0), "raak")
	check_equal(first_eater, [victim] as Array[Person], "de jarige neemt de eerste hap")
	check_equal(_accident._order[0], victim, "en gaat als eerste")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 12.0), "alles ligt")
	check(victim.health.is_dead and victim.health.last_cause == &"cake" and not victim.was_attacked(), "door de taart")
	check(_accident._order.size() >= 4, "en de anderen ook")
	check(not _entry.can_perform(), "geen taart, geen verjaardag")


## Voor elk bureau: wie genoteerd staat, komt, ook als hij net elders is.
func test_de_jarige_is_er_altijd_en_zonder_middel_leeft_iedereen() -> void:
	for index: int in [0, 7]:
		await _start(11 + index)
		var victim := _panel.owner_of(_desk(index))
		_panel.noted = _desk(index)
		check(_entry.perform(_player), "ingevoerd")
		check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.EATING, 160.0), "taart")
		check(_treat.attending().has(victim), "%s is er" % victim.display_name)
		check(not _entry.can_be_done_by(_player), "nu niet meer te wijzigen")
		check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_CAKE_BUSY"), "reden")
		check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.WAITING, 40.0), "loopt af")
		check(_treat.eaters.size() >= 4, "iedereen at uiteindelijk")
		check(not victim.health.is_dead, "gewone taart")
		check(_treat.honoured == null and _entry.can_be_done_by(_player), "opnieuw proberen kan")


func test_verkeerde_naam_en_overleden_jarige() -> void:
	await _start()
	_panel.noted = _desk(2)
	check(_entry.perform(_player), "eerst de een")
	var next := _treat._next
	_panel.noted = _desk(5)
	check(_entry.perform(_player), "toch een ander")
	check_equal(_treat.honoured, _panel.owner_of(_desk(5)), "de laatste telt")
	check(_treat._next <= next, "schuift niet op")
	_treat.honoured.health.take_damage(INF, &"test")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(_desk(5))}), "daar werkt niemand meer")
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.EATING, 160.0), "de rest eet gewoon")
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.WAITING, 40.0), "en gaat weer weg")


func test_middel_raakt_nooit_op() -> void:
	await _start()
	check(not _take.is_innocent() and not _sabotage.is_innocent() and not _entry.is_innocent(), "gezien worden telt")
	_take.perform(_player)
	await steps(90)
	check(_take.is_done, "zolang hij het heeft, komt er geen nieuw")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if OfficeRoom.at(get_tree(), person.global_position) == OfficeRoom.at(get_tree(), _sabotage.global_position):
			person.global_position = Vector3(0, 0, 3)
	var guest := _panel.owner_of(_desk(1))
	guest.take_control(self, 30)
	guest.sit_at(Transform3D(Basis.IDENTITY, _accident.global_position * Vector3(1, 0, 1) + Vector3(-3, 0, 2)))
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_COLLEAGUES"), "er zit iemand")
	guest.sit_at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	check(_sabotage.can_be_done_by(_player), "nu wel")
	check(_sabotage.perform(_player), "bewerkt")
	await steps(90)
	check(not _take.is_done and _take.model.visible, "er staat een nieuw blik")
	_sabotage.restore()
	_take.perform(_player)
	check(_sabotage.can_perform() and not _sabotage.is_missing_item(_player), "kan opnieuw")


## De bewaker is te ontlopen: hij kijkt niet altijd naar het scherm.
func test_er_is_een_moment_bij_de_bewaking() -> void:
	await _start()
	_player.global_position = _entry.global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, 0.9)
	var guard: Watcher
	for watcher: Watcher in get_tree().get_nodes_in_group("watchers"):
		if watcher is GuardDuty:
			guard = watcher
	var longest := 0
	var current := 0
	for i in 150 * 6:
		await steps(10)
		current = 0 if guard.can_see(_player) else current + 1
		longest = maxi(longest, current)
		if longest / 6.0 > 5.0:
			break
	check(longest / 6.0 > 5.0, "langste moment ongezien: %.0f s" % (longest / 6.0))
