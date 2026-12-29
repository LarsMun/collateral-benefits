extends TestCase
## The copier as a puzzle on the real floor: key, security,
## and a print job in the name of whoever the player chose.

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
	_accident = get_tree().get_first_node_in_group("copiers").get_node("CopierAccident")
	_sabotage = _accident.get_node("Sabotage")
	_order = _accident.get_node("PrintOrder")
	_key = get_tree().get_first_node_in_group("key_cabinets").get_node("PanelKey")
	for each in _round.plans:
		if each.cause == &"copier":
			_plan = each
	_victim = _panel.owner_of(_desk(index))


func _desk(index: int) -> Workstation:
	return get_tree().get_nodes_in_group("workstations")[index]


func _note(index: int = 3) -> void:
	(_desk(index).get_node("NetworkLabel") as NetworkLabel).perform(_player)


## Without witnesses: this is about the keys, not about getting caught.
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
	check(await until(func() -> bool: return is_done[0], 5.0), "%s succeeded" % sabotage.label)
	Input.action_release("interact")
	await steps(5)
	pocket_pencil(_player)


func _stand_at(place: Node3D, offset: Vector3) -> void:
	var at := place.to_global(offset)
	var free := NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, at)
	_player.global_position = Vector3(free.x, 0.05, free.z)


## Whoever happened to walk there does not matter here.
func _clear_spot() -> void:
	_accident.is_in_use() # looks up the spot
	_accident.spot.occupant = null


func _is_free() -> bool:
	return _order.owner_on_way == null and _accident._reserved_for == null and _accident._near_misses_left == 1 \
			and not _order._visit.is_active()


func test_whole_chain_with_the_key() -> void:
	for index: int in [3, 9]:
		await _start(index)
		_blind_everyone()
		check_equal(_plan.steps.size(), 3, "three steps")
		_stand_at(_key, Vector3(0, 0, 0.7))
		await _hold_e(_key)
		check(Items.of(_player).has(TakePanelKey.ITEM), "key in pocket")
		var copier: Node3D = _accident.get_parent()
		await until(func() -> bool: return _accident._user() == null, 20.0)
		_stand_at(copier, Vector3(-1.9, 0, 0.4))
		await _hold_e(_sabotage)
		check_equal(_accident.phase, Accident.Phase.ARMED, "guard removed")
		_note(index)
		await until(func() -> bool: return _order.blocked_reason(_player).is_empty(), 30.0)
		_stand_at(copier, Vector3(0.6, 0, 1.3))
		await _hold_e(_order)
		check_equal(_order.owner_on_way, _victim, "the owner of the number")
		await steps(15)
		check(_plan.is_complete(), "plan complete")
		check(not _order.can_perform(), "one job at a time")
		_player.global_position = Vector3(0, 0.05, 2.4)
		check(await until(func() -> bool: return _victim.health.is_dead, 60.0), "hit at %d" % index)
		check_equal(_victim.health.last_cause, &"copier", "by the machine")
		check(not _victim.was_attacked(), "an accident")
		var dead := get_tree().get_nodes_in_group("staff").filter(func(person: Person) -> bool: return person.health.is_dead)
		check_equal(dead, [_victim], "and nobody else")
		await steps(30)
		check(_order.owner_on_way == null and _accident._reserved_for == null, "cleaned up")
		check(not _order.can_perform(), "broken is broken")


func test_wrong_order_gives_a_reason() -> void:
	await _start()
	check_equal(_sabotage.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"panel_key")}), "first the key")
	check(not _sabotage.can_be_done_by(_player), "without key it cannot")
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_NO_NUMBER"), "without number")
	_note()
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_GUARD_ON"), "security is still on")
	check(not _order.perform(_player) and not _order.has_sent, "nothing goes out")
	_key.perform(_player)
	check(_sabotage.can_be_done_by(_player), "with key it can")
	_sabotage.perform(_player)
	check(Items.of(_player).has(&"panel_key"), "the key stays")
	_victim.health.take_damage(INF, &"test")
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(_panel.noted)}), "nobody works there anymore")
	_note(5)
	var other: Person = _panel.owner_of(_desk(6))
	_clear_spot()
	_accident.spot.claim(other)
	check_equal(_order.blocked_reason(_player), Texts.one("BLOCKED_COPIER_BUSY"), "wait a moment")
	_accident.spot.release(other)
	check(_order.can_be_done_by(_player), "new number, new chance")


## Called away by the fire alarm on the way: he still comes afterwards.
func test_fire_alarm_on_the_way() -> void:
	await _start()
	_note()
	_key.perform(_player)
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "sent")
	await steps(60)
	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	await steps(300)
	check(not _victim.health.is_dead, "fire comes first")
	check(await until(func() -> bool: return _victim.health.is_dead, 120.0), "afterwards he still picks it up")
	check_equal(_victim.health.last_cause, &"copier", "by the machine")


func test_fails_then_again() -> void:
	await _start()
	_note()
	_key.perform(_player)
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "sent")
	var speed: float = Routine.of(_victim)._base_speed
	# Knocked out on the way: the job lapses.
	await steps(60)
	_victim.knock_out(4.0)
	await steps(200)
	check(_is_free(), "everything free again")
	check(await until(func() -> bool: return not _victim.is_unconscious() and is_equal_approx(_victim.walk_speed, speed), 10.0), "normal pace")
	_clear_spot()
	check(_order.perform(_player), "sending again works")
	# He is almost there, and then someone turns security back on.
	_sabotage.restore()
	check(await until(func() -> bool: return _order.owner_on_way == null, 60.0), "he picks it up and goes")
	await steps(300)
	check(not _victim.health.is_dead and _is_free(), "nothing happened")
	check(_sabotage.can_be_done_by(_player), "security can come off again")
	_sabotage.perform(_player)
	_clear_spot()
	check(_order.perform(_player), "third time")
	check(await until(func() -> bool: return _victim.health.is_dead, 60.0), "hit")


func test_key_comes_back() -> void:
	await _start()
	_key.perform(_player)
	check(not _key.can_perform(), "gone is gone")
	await steps(90)
	check(not _key.can_perform(), "as long as he has it")
	Items.of(_player).remove(TakePanelKey.ITEM)
	await steps(90)
	check(_key.can_perform() and _key._model.visible, "a spare hangs there")


func test_taking_the_key_can_be_seen() -> void:
	await _start()
	check(not _key.is_innocent(), "that belongs to security")
	check(_order.is_innocent(), "anyone may print")


func test_texts() -> void:
	for key: String in ["KEY", "GUARD", "PRINT"]:
		check_equal(Texts.count("PLAN_COPIER_%s_HINT" % key), 3, "three hints per step")
		for part: String in ["NOTE", "COMMENT"]:
			check(Texts.has("PLAN_COPIER_%s_%s" % [key, part]), key + part)
	for key: String in ["PRINT_LINE", "PRINT_JAM_LINE", "PRINT_FINE", "COPIER_PRINT_JAM"]:
		check(Texts.count(key) >= 2, key)
