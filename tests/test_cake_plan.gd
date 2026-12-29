extends TestCase
## The cake as a puzzle: poison from the workshop, birthday at security, cake.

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
	# Out of sight: this is not about getting caught.
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_treat = get_tree().get_first_node_in_group("treat_break")
	_entry = get_tree().get_first_node_in_group("guard_consoles").get_node("BirthdayEntry")
	_take = get_tree().get_first_node_in_group(CakePlan.CRATE).get_node("TakeRatPoison")
	_sabotage = get_tree().get_first_node_in_group("cakes").get_node("CakeAccident/Sabotage")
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


## Puts the player on the nearest walk point and presses E until it worked.
func _use(target: Sabotage, from: Vector3) -> bool:
	var map := _player.get_world_3d().navigation_map
	var place := NavigationServer3D.map_get_closest_point(map, from)
	_player.global_position = Vector3(place.x, 0.05, place.z)
	pocket_pencil(_player, false)
	await steps(6)
	check(_player.pencil.prompt.begins_with(Texts.one(target.label)), "prompt at %s: %s" % [target.name, _player.pencil.prompt])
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
	check(await until(func() -> bool: return EmptyRoom.is_deserted(_sabotage), 25.0), "canteen empty")


func test_whole_chain_with_the_key() -> void:
	await _start()
	_blind_everyone()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "three steps")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"rat_poison")}), "without poison")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_NO_NUMBER"), "without number")
	check(not _entry.perform(_player), "and so no birthday")
	check(await _use(_take, _take.global_position + Vector3(-0.8, 0, 0.2)), "tin taken")
	check(Items.of(_player).has(&"rat_poison") and not _take.model.visible, "in his pocket")
	check_equal(plan.done_count(), 1, "stap 1")
	await _empty_canteen()
	check(await _use(_sabotage, _accident.global_position + Vector3(0, 0, 1.2)), "cake tampered with")
	check(not Items.of(_player).has(&"rat_poison"), "tin is used up")
	check_equal(plan.done_count(), 2, "step 3 may come before step 2")
	var desk := _desk(4)
	var victim := _panel.owner_of(desk)
	(desk.get_node("NetworkLabel") as NetworkLabel).perform(_player)
	var planned := _treat._next
	check(await _use(_entry, _entry.global_position + Vector3(0, 0, 1.0)), "birthday entered")
	check(plan.is_complete(), "plan complete")
	check(_treat._next <= planned and _treat._next <= _treat._clock + TreatBreak.BIRTHDAY_LEAD, "cake comes earlier")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_BIRTHDAY"), "not twice")
	_player.global_position = Vector3(0, 0.05, 2.4)
	var first_eater: Array[Person] = []
	_treat.bitten.connect(func(eaters: Array[Person]) -> void:
		if first_eater.is_empty():
			first_eater.append_array(eaters))
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.CHEERING, 150.0), "they come")
	check(_treat.attending().has(victim), "with the birthday person present")
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 30.0), "hit")
	check_equal(first_eater, [victim] as Array[Person], "the birthday person takes the first bite")
	check_equal(_accident._order[0], victim, "and goes first")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 12.0), "everyone is down")
	check(victim.health.is_dead and victim.health.last_cause == &"cake" and not victim.was_attacked(), "by the cake")
	check(_accident._order.size() >= 4, "and the others too")
	check(not _entry.can_perform(), "no cake, no birthday")


## For every desk: whoever is noted comes, even if he is elsewhere just then.
func test_birthday_person_always_comes_and_without_poison_everyone_lives() -> void:
	for index: int in [0, 7]:
		await _start(11 + index)
		var victim := _panel.owner_of(_desk(index))
		_panel.noted = _desk(index)
		check(_entry.perform(_player), "entered")
		check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.EATING, 160.0), "cake")
		check(_treat.attending().has(victim), "%s is there" % victim.display_name)
		check(not _entry.can_be_done_by(_player), "can no longer be changed now")
		check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_CAKE_BUSY"), "reason")
		check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.WAITING, 40.0), "ends")
		check(_treat.eaters.size() >= 4, "everyone ate in the end")
		check(not victim.health.is_dead, "ordinary cake")
		check(_treat.honoured == null and _entry.can_be_done_by(_player), "trying again is possible")


func test_wrong_name_and_dead_birthday_person() -> void:
	await _start()
	_panel.noted = _desk(2)
	check(_entry.perform(_player), "first one")
	var next := _treat._next
	_panel.noted = _desk(5)
	check(_entry.perform(_player), "then another after all")
	check_equal(_treat.honoured, _panel.owner_of(_desk(5)), "the last one counts")
	check(_treat._next <= next, "does not move later")
	_treat.honoured.health.take_damage(INF, &"test")
	check_equal(_entry.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(_desk(5))}), "nobody works there any more")
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.EATING, 160.0), "the rest just eats")
	check(await until(func() -> bool: return _treat.stage == TreatBreak.Stage.WAITING, 40.0), "and leaves again")


func test_poison_never_runs_out() -> void:
	await _start()
	check(not _take.is_innocent() and not _sabotage.is_innocent() and not _entry.is_innocent(), "being seen counts")
	_take.perform(_player)
	await steps(90)
	check(_take.is_done, "as long as he has it, no new one appears")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if Room.at(get_tree(), person.global_position) == Room.at(get_tree(), _sabotage.global_position):
			person.global_position = Vector3(0, 0, 3)
	var guest := _panel.owner_of(_desk(1))
	guest.take_control(self, 30)
	guest.sit_at(Transform3D(Basis.IDENTITY, _accident.global_position * Vector3(1, 0, 1) + Vector3(-3, 0, 2)))
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_COLLEAGUES"), "someone is sitting there")
	guest.sit_at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 3)))
	check(_sabotage.can_be_done_by(_player), "now it works")
	check(_sabotage.perform(_player), "tampered with")
	await steps(90)
	check(not _take.is_done and _take.model.visible, "there is a new tin")
	_sabotage.restore()
	_take.perform(_player)
	check(_sabotage.can_perform() and not _sabotage.is_missing_item(_player), "can be done again")


## The guard can be avoided: he does not always watch the screen.
func test_there_is_a_moment_at_security() -> void:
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
	check(longest / 6.0 > 5.0, "longest unseen moment: %.0f s" % (longest / 6.0))
