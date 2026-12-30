extends TestCase
## The coffee machine as a puzzle: descaler, flap, refill, and a cup to
## the desk of whoever the player picks.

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
	# Out of sight: this is not about getting caught.
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_coffee = CoffeePlan.all_machines(get_tree())[0]
	_fault = _coffee.get_parent().get_node("CoffeeFault")
	_take = get_tree().get_first_node_in_group("cleaning_carts").get_node("TakeDescaler")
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


func _handyman() -> Person:
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.role == Roles.HANDYMAN:
			return person
	return null


## In front of the machine, `side` to the right.
func _before(target: Node3D, side: float) -> Vector3:
	return target.global_position + _coffee.global_basis * Vector3(side, 0, 0.7)


## Nobody else comes for coffee: only the cup on the desk counts.
func _close_canteen() -> void:
	_coffee.spot.claim(_handyman())


func _prepare() -> void:
	Items.of(_player).add(&"descaler")
	_coffee.open_flap()
	check(_fill.perform(_player), "filled")


func test_whole_chain_up_to_the_desk() -> void:
	await _start()
	_blind_everyone()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "three steps")
	check(not (_coffee.get_node("Can") as Node3D).visible, "no jerrycan up for grabs")
	check_equal(_fill.blocked_reason(_player), Texts.one("BLOCKED_FLAP"), "flap closed")
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "ordinary coffee")
	check(await _use(_take, _take.global_position + Vector3(0.1, 0, -0.8)), "descaler taken")
	check_equal(plan.done_count(), 1, "stap 1")
	check(await _use(_fault, _before(_fault, 0.0)), "storing gemeld")
	check(not _coffee.is_flap_open, "reporting is not open yet")
	_player.global_position = Vector3(0, 0.05, 2.4)
	check(await until(func() -> bool: return _coffee.is_flap_open, 60.0), "the handyman opens it")
	check(Reach.flat_distance(_handyman().global_position, _fault.global_position) < 2.0, "and stands next to it")
	check(await until(func() -> bool: return not _fault.is_in_group(FaultReport.GROUP), 40.0), "he leaves again")
	await steps(15)
	check(_coffee.is_flap_open and plan.done_count() == 2, "and leaves the flap open")
	check(_coffee.spot.occupant != _handyman(), "the machine is free again")
	check(await _use(_fill, _before(_fill, -0.2)), "refilled")
	check(plan.is_complete(), "plan complete")
	check(not Items.of(_player).has(&"descaler") and _coffee.phase == Accident.Phase.ARMED, "armed")
	_close_canteen()
	check(await _use(_pour, _before(_pour, 0.2)), "cup poured")
	check(await _use(_take_cup, _before(_pour, 0.2)), "cup taken")
	check(Items.of(_player).has(&"coffee_cup") and _pour.can_be_done_by(_player), "a new cup is possible")
	var desk := _desk(6)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	check(await _use(cup, desk.to_global(Vector3(-0.6, 0, 1.3))), "cup on the desk")
	check(not Items.of(_player).has(&"coffee_cup"), "out of his pocket")
	_player.global_position = Vector3(0, 0.05, 2.4)
	check(await until(func() -> bool: return _coffee.has_served(victim), 150.0), "the owner drinks it up")
	check(await until(func() -> bool: return victim.health.is_dead, 25.0), "and that was it")
	check_equal(victim.health.last_cause, &"coffee", "by the coffee")
	check(not victim.was_attacked(), "an accident")
	check_equal(_coffee._served, [victim] as Array[Person], "and nobody else")
	check_equal(cup.stage, DeskCup.Stage.EMPTY, "cup is gone")
	await _check_not_in_furniture(victim)


## A victim at his desk folds up without sinking into desk or chair.
func _check_not_in_furniture(victim: Person) -> void:
	var dose: CoffeeDose = null
	for child in _coffee.get_children():
		if child is CoffeeDose and child._person == victim:
			dose = child
	check(dose != null and await until(dose.is_collapsed, 6.0), "collapses")
	await steps(30)
	var space := victim.get_world_3d().direct_space_state
	for bone: String in ["Head", "Hips", "Chest", "Wrist.L", "Wrist.R", "Foot.L", "Foot.R"]:
		var at := victim.look.bone_position(bone)
		var query := PhysicsPointQueryParameters3D.new()
		query.position = Vector3(at.x, maxf(at.y, 0.12), at.z)
		query.collision_mask = CoffeeDose.SOLID
		check(space.intersect_point(query, 1).is_empty(), "%s not in the furniture (%s)" % [bone, at])


## The coffee puzzle and the wrench need him, whatever his personality.
func test_handyman_comes_with_every_personality() -> void:
	var rng := RandomNumberGenerator.new()
	for personality: StaffProfile.Personality in StaffProfile.Personality.values():
		await _start()
		var handyman: Person
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.profile.role.repairs_faults:
				handyman = person
		handyman.profile.personality = personality
		handyman.walk_speed = StaffSpawner.walk_speed_for(personality, rng)
		Routine.of(handyman).plan([])
		var name: String = StaffProfile.Personality.keys()[personality]
		check(_fault.perform(_player), "%s: fault reported" % name)
		check(await until(func() -> bool: return _coffee.is_flap_open, CoffeeFault.PATIENCE - 5.0),
				"%s: the lid is open" % name)
		check(_fault._waited < CoffeeFault.PATIENCE and _fault._alone < CoffeeFault.SELF_SERVICE_TIME,
				"%s: he opened it himself, not the machine" % name)


func test_without_handyman() -> void:
	for is_dead: bool in [true, false]:
		await _start()
		_player.global_position = _before(_fault, 0.0)
		if is_dead:
			_handyman().health.take_damage(INF, &"test")
			check(_fault.perform(_player), "reporting is possible")
		else: # taken out on the way
			check(_fault.perform(_player), "reporting is possible")
			await steps(60)
			_handyman().knock_out(200.0)
		check(await until(func() -> bool: return _coffee.is_flap_open, 12.0), "then the machine does it itself")
		check(not _fault.is_in_group(FaultReport.GROUP), "report closed")


func test_wrong_order_and_again() -> void:
	await _start()
	check(not _take.is_innocent() and not _fill.is_innocent(), "being seen counts")
	_coffee.open_flap()
	check_equal(_fill.blocked_reason(_player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"descaler")}), "open, but no descaler")
	check(not _fault.can_perform(), "fault is already fixed")
	_take.perform(_player)
	check(_fill.can_be_done_by(_player), "now it works")
	_fill.perform(_player)
	await steps(90)
	check(not _take.is_done, "there is a new jerrycan again")
	_fill.restore()
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "ordinary coffee again")
	_take.perform(_player)
	check(_fill.can_be_done_by(_player), "can be done again")


func test_taking_the_cup_back_and_dead_owner() -> void:
	await _start()
	_prepare()
	_close_canteen()
	_pour.perform(_player)
	check(_take_cup.perform(_player), "taken")
	_pour.perform(_player)
	check_equal(_take_cup.blocked_reason(_player), Texts.one("BLOCKED_ONE_CUP"), "one at a time")
	var desk := _desk(3)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	victim.take_control(self, 30) # he is busy for a moment
	check(cup.perform(_player), "put down")
	await steps(300)
	check(not _coffee.has_served(victim), "does not drink while something else keeps him busy")
	check(cup.perform(_player) and Items.of(_player).has(&"coffee_cup"), "and taken again")
	victim.release_control(self)
	victim.health.take_damage(INF, &"test")
	check_equal(cup.blocked_reason(_player), Texts.one("BLOCKED_NOBODY", {"number": _panel.number_of(desk)}), "nobody drinks there any more")
	check(not cup.perform(_player) and Items.of(_player).has(&"coffee_cup"), "cup stays in his pocket")
	check((_desk(4).get_node("DeskCup") as DeskCup).can_be_done_by(_player), "another desk is possible")


## Who is called away before the sip leaves the cup and comes back.
func test_disturbed_before_the_sip() -> void:
	await _start()
	_prepare()
	_close_canteen()
	var desk := _desk(3)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	Items.of(_player).add(&"coffee_cup")
	cup.perform(_player)
	check(await until(func() -> bool: return cup.stage == DeskCup.Stage.DRINKING, 150.0), "he picks it up")
	await steps(30)
	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	check(await until(func() -> bool: return cup.stage == DeskCup.Stage.WAITING, 10.0), "alarm: cup stays")
	check(not victim.health.is_dead, "nothing drunk")
	check(await until(func() -> bool: return victim.health.is_dead, 250.0), "still later")
	check_equal(victim.health.last_cause, &"coffee", "by the coffee")


func test_supply_and_cup_at_the_machine() -> void:
	await _start()
	_prepare()
	_close_canteen()
	for i in 3:
		check_equal(_coffee.phase, Accident.Phase.ARMED, "cup %d" % (i + 1))
		check(_pour.perform(_player), "tappen")
		_take_cup.perform(_player)
		Items.of(_player).remove(&"coffee_cup")
	check_equal(_coffee.phase, Accident.Phase.DONE, "empty after three cups")
	check_equal(_pour.blocked_reason(_player), Texts.one("BLOCKED_PLAIN_COFFEE"), "nothing more comes")


## Without intervention coffee simply stays coffee.
func test_ordinary_coffee_stays_ordinary() -> void:
	await _start()
	await steps(90 * 60)
	check(_coffee._served.is_empty(), "nobody swallowed anything")
	check(not _coffee.is_flap_open, "flap closed")


## With two machines, a cup is served by the one it was taken from, not by the
## one nearest to the desk. Only the canteen machine is sabotaged; the other
## stands next to the desk.
func test_a_cup_stays_with_its_machine() -> void:
	await _start()
	_blind_everyone()
	var other_machine: Node3D = preload("res://world/furniture/coffee_machine.tscn").instantiate()
	other_machine.remove_from_group("coffee_machines")
	_level.add_child(other_machine)
	other_machine.global_position = _desk(3).global_position + Vector3(0, 0, -2.0)
	var other: CoffeeAccident = preload("res://accidents/coffee/coffee_accident.tscn").instantiate()
	other_machine.add_child(other)
	await steps(5)
	var desk := _desk(3)
	var victim := _panel.owner_of(desk)
	var cup: DeskCup = desk.get_node("DeskCup")
	cup.coffee = other # as if the other one were nearest to this desk
	_prepare()
	_close_canteen()
	check_equal(other.phase, Accident.Phase.IDLE, "the other machine is untouched")
	_pour.perform(_player)
	check(_take_cup.perform(_player), "taken from the canteen machine")
	check(cup.perform(_player), "put down")
	check_equal(cup.coffee, _coffee, "the cup belongs to the machine it came from")
	check(cup.perform(_player), "taken back")
	cup.coffee = other
	check(cup.perform(_player), "put down again")
	check_equal(cup.coffee, _coffee, "and still does after being taken back")
	check(await until(func() -> bool: return _coffee.has_served(victim), 150.0), "the owner drinks it")
	check(await until(func() -> bool: return victim.health.is_dead, 25.0), "and dies of it")
	check_equal(victim.health.last_cause, &"coffee", "by the coffee")
	check(not other.has_served(victim), "the dose was not from the machine next to the desk")
	check(other._served.is_empty(), "that one served nobody")
	check_equal(cup.stage, DeskCup.Stage.EMPTY, "cup is gone")
