extends TestCase
## The window puzzle in the real level: screwdriver, window frame, and
## someone who gets too warm.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _player: Consultant
var _heating: Heating
var _accident: WindowAccident
var _sabotage: Sabotage
var _plan: AccidentPlan


func _start() -> void:
	_level = LEVEL.instantiate()
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(10)
	_player = get_tree().get_first_node_in_group("player")
	_heating = get_tree().get_first_node_in_group("loose_windows").get_parent().get_node("Heating")
	_accident = get_tree().get_first_node_in_group("loose_windows").get_node("WindowAccident")
	_sabotage = _accident.get_node("Sabotage")
	for plan: AccidentPlan in get_tree().get_nodes_in_group("accident_plan"):
		if plan.cause == &"window":
			_plan = plan


## A knob where someone sits now.
func _occupied_knob() -> RadiatorKnob:
	for knob in _heating.knobs:
		if knob._sitter() != null:
			return knob
	return null


## Turns an occupied knob open and waits until someone sits there puffing.
func _warm_someone() -> RadiatorKnob:
	check(await until(func() -> bool: return _occupied_knob() != null, 60.0), "someone sits at a desk")
	var knob := _occupied_knob()
	check(knob.perform(_player), "knob open")
	check(await until(func() -> bool: return is_instance_valid(knob.guest), 20.0), "someone gets warm")
	return knob


func _fans(person: Person) -> int:
	return person.look._skeleton.get_children().filter(func(node: Node) -> bool: return node is Fanning).size()


func test_every_column_has_a_knob() -> void:
	await _start()
	check_equal(_heating.knobs.size(), 5, "five columns")
	check_equal(_heating.knobs.map(func(knob: RadiatorKnob) -> float: return knob.side), [1.0, 1.0, 1.0, -1.0, 1.0],
			"the column between two windows gets its knob on the near side of the next one")
	for knob in _heating.knobs:
		check_equal(knob.desks.size(), 2, "%s: two desks" % knob.name)
		check(knob.is_innocent(), "not a sabotage")
		# From somewhere along the windows this knob wins the prompt, and nothing else.
		var wins := false
		for x: float in [-0.5, 0.0, 0.5]:
			_player.global_position = _player_place(knob.global_position + Vector3(x, 0, 0.6))
			await steps(3)
			wins = wins or _player.pencil._nearest_sabotage() == knob
		check(wins, "%s can be operated" % knob.name)


func _player_place(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.05, at.z)


func test_the_window_prompt_stays_with_the_window() -> void:
	await _start()
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await steps(3)
	check_equal(_player.pencil._nearest_sabotage(), _sabotage, "the window wins")


func test_fixed_window_then_he_only_cools_off() -> void:
	await _start()
	var aired: Array[Person] = []
	_heating.aired.connect(func(person: Person) -> void: aired.append(person))
	check(await until(func() -> bool: return _occupied_knob() != null, 60.0), "someone is sitting")
	_player.global_position = _player_place(_occupied_knob().global_position + Vector3(0, 0, 0.65))
	await steps(3)
	var knob := await _warm_someone()
	var trip := knob.guest
	var trip_id := trip.get_instance_id()
	var person := trip.person
	check(person.is_seated, "he puffs on his chair")
	check_equal(_fans(person), 1, "and fans")
	check(not knob.can_perform(), "is already open")
	check(get_tree().get_nodes_in_group("watchers").all(func(watcher: Watcher) -> bool: return not watcher.saw_player), "nobody is a witness")
	check(await until(func() -> bool: return not aired.is_empty(), 90.0), "comes to the window")
	check_equal(aired[0] if not aired.is_empty() else null, person, "the right person")
	check(not knob.is_open(), "the knob dropped by itself")
	check(knob.can_perform(), "and can be used again")
	check(await until(func() -> bool: return not is_instance_id_valid(trip_id), 20.0), "and leaves again")
	check(not person.health.is_dead, "still alive")
	check_equal(_fans(person), 0, "paper is gone")
	check(await until(func() -> bool: return person.controller == Routine.of(person), 5.0), "routine runs again")
	check(_plan.step(WindowPlan.AIR).is_done, "the step counts, also with a fixed window")
	check(not _plan.is_complete(), "the plan is not complete yet")


func test_a_second_knob_closes_the_first() -> void:
	await _start()
	var knob := await _warm_someone()
	var person := knob.guest.person
	var other: RadiatorKnob = _heating.knobs[(_heating.knobs.find(knob) + 1) % 5]
	check(other.perform(_player), "second knob")
	check(not knob.is_open() and other.is_open(), "one at a time")
	await steps(3)
	check(person.is_seated and not person.controller is FreshAir, "the first recovers and stays seated")


func test_without_visit_the_knob_drops() -> void:
	await _start()
	var knob := _heating.knobs[0]
	knob.desks.clear()
	knob.perform(_player)
	check(await until(func() -> bool: return not knob.is_open(), RadiatorKnob.OPEN_TIME + 2.0), "closes by itself")
	check(knob.can_perform(), "and usable again")


func test_called_away_or_dead_cleans_up() -> void:
	await _start()
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	person.take_control(self, 20)
	await steps(120)
	check(not is_instance_valid(trip), "fright breaks it off")
	check_equal(_fans(person), 0, "without paper")
	person.release_control(self)
	knob.cool()
	var second := await _warm_someone()
	trip = second.guest
	person = trip.person
	check(await until(func() -> bool: return trip.stage == FreshAir.Stage.WALKING, 60.0), "on the way")
	var spot := trip._spot
	check_equal(spot.occupant, person, "the spot is his")
	person.health.take_damage(INF, &"other")
	await steps(5)
	check(spot.is_free() and not is_instance_valid(trip), "spot free again")


func test_fire_alarm_comes_first() -> void:
	await _start()
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	var alarm := Gathering.new()
	alarm.priority = 7
	stage.add_child(alarm)
	alarm.call_person(person, Vector3(0, 0, 4.5), Vector3.ZERO)
	check(await until(func() -> bool: return alarm.arrived_count() == 1, 60.0), "he goes to the assembly point")
	check(not is_instance_valid(trip), "and forgets the heat")
	check(person.walk_speed > 2.1, "at the alarm's pace")
	alarm.dismiss()
	check(await until(func() -> bool: return person.controller is Routine or person.controller is FreshAir, 10.0), "then carries on")
	check(person.walk_speed < 2.2, "at his own pace")


## Everything in a row, with the real keys for taking and unscrewing.
func test_the_whole_chain() -> void:
	await _start()
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var watcher := Watcher.of(person)
		if watcher != null:
			watcher.free() # getting caught is another test
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await _hold_interact(150)
	check(not _sabotage.is_done, "without a screwdriver nothing happens")
	var tool: ThrownItem = null
	for node in get_tree().get_nodes_in_group(ThrownItem.GROUP):
		if (node as ThrownItem).kind == ThrownItem.Kind.SCREWDRIVER:
			tool = node
	check(tool != null, "there is a screwdriver")
	if tool == null:
		return
	_player.fight.take_weapon(tool)
	_player.fight.toggle_hidden()
	await steps(20)
	check(_plan.step(WindowPlan.TOOL).is_done, "stap 1")
	# First make someone hot; then the window is his and nobody comes in between.
	check(await until(func() -> bool: return _heating.fresh_air_spot().is_free(), 60.0), "nobody at the window")
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	trip._left = 60.0
	check(await until(func() -> bool: return trip._spot != null and _sabotage.can_be_done_by(_player), 50.0), "he wants to go to the window")
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await _hold_interact(150)
	check(_sabotage.is_done, "unscrewed while he puffs")
	await steps(20)
	check(_plan.step(WindowPlan.FRAME).is_done, "stap 2")
	_player.global_position = Vector3(0, 0.05, 2.4)
	trip._left = 0.0
	check(await until(func() -> bool: return _plan.is_complete(), 90.0), "step 3, plan complete")
	check(await until(func() -> bool: return person.health.is_dead, 30.0), "and he falls")
	check_equal(person.health.last_cause, &"window", "through the window")
	await steps(5)
	check(not knob.can_perform(), "without a window there is nothing left to get")
	check(get_tree().get_nodes_in_group("spots").all(func(spot: Spot) -> bool: return spot.occupant != person), "no spot taken")
	await steps(900)
	for other: Person in get_tree().get_nodes_in_group("staff"):
		check(not other.controller is FreshAir, "nobody goes there anymore")


func _hold_interact(count: int) -> void:
	await steps(3)
	Input.action_press("interact")
	await steps(count)
	Input.action_release("interact")
	await steps(3)
