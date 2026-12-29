extends TestCase
## The suds as a puzzle: take the bucket, remove the board, and then hurry. On the real
## floor, plus the rules for who runs and who sees a board.

const LEVEL := preload("res://office/play_office.tscn")
const PERSON := preload("res://people/person.tscn")
const PUDDLE := preload("res://accidents/suds/suds_puddle.tscn")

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
	# This is not about getting caught.
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)
	_suds = get_tree().get_first_node_in_group("cleaning_buckets").get_node("SudsBucket")
	_tip = _suds.get_node("Sabotage")
	_take = _suds.get_node("Take")
	_pour = _suds.get_node("Pour")
	_board = _suds.board
	_alarm = get_tree().get_first_node_in_group("fire_alarm")
	for each in _round.plans:
		if each.cause == &"suds":
			_plan = each


## A point on the corridor route from the open office to the lifts, and the walking direction.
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
			if Room.at(get_tree(), point) == null and Reach.flat_distance(point, _alarm.assembly_point()) > 5.5:
				return Transform3D(Basis.looking_at(Vector3(ahead.x, 0, ahead.z)), Vector3(point.x, 0.05, point.z))
	check(false, "no corridor on the route")
	return Transform3D.IDENTITY


func _hold_e(sabotage: Sabotage) -> void:
	pocket_pencil(_player, false)
	await steps(5)
	check_equal(_player.pencil.prompt, Texts.one(sabotage.label), "prompt")
	var is_done := [false]
	sabotage.performed.connect(func() -> void: is_done[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("interact")
	check(await until(func() -> bool: return is_done[0], 5.0), "%s succeeded" % sabotage.label)
	Input.action_release("interact")
	await steps(3)
	pocket_pencil(_player)


func _step_aside() -> void:
	_player.global_position = Vector3(4.2, 0.05, 1.2)


func _dead() -> Array:
	return get_tree().get_nodes_in_group("staff").filter(func(person: Person) -> bool: return person.health.is_dead)


## Takes the bucket and pours it out in the middle of the corridor route.
func _spill_on_route() -> void:
	var route := _on_route()
	check(_take.perform(_player), "bucket taken")
	_player.global_transform = route.translated(route.basis.z * 1.8)
	await steps(3)
	check(_pour.perform(_player), "poured out")
	check(Reach.flat_distance(_suds.puddle.global_position, route.origin) < 1.2, "lies on the route")
	_step_aside()


func test_whole_chain() -> void:
	for staff_seed: int in [11, 7]:
		await _start(staff_seed)
		check_equal(_plan.steps.size(), 3, "three steps")
		check(_board != null, "there is a board")
		await _spill_on_route()
		await steps(15)
		check(_plan.step(SudsPlan.SPILL).is_done and _plan.done_count() == 1, "stap 1")
		check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "the cleaner puts the board by it")
		check_equal(_board.carrier, null, "board stands")
		check(_dead().is_empty(), "whoever walked there is still alive")
		_player.global_position = _board.global_position * Vector3(1, 0, 1) + Vector3(0.0, 0.05, 0.0)
		await _hold_e(_board)
		check(not _suds.puddle.is_marked(), "board gone")
		_step_aside()
		await steps(15)
		check(_plan.done_count() == 2 or _plan.is_complete(), "stap 2")
		_alarm.ring()
		check(await until(func() -> bool: return not _dead().is_empty(), 25.0), "someone does not make the lift")
		check(_plan.is_complete(), "plan complete")
		await steps(600)
		var dead := _dead()
		for person: Person in dead:
			check_equal(person.health.last_cause, &"suds", "by the suds")
			check(not person.was_attacked(), "an accident")
		check_equal(dead.size(), 1, "one death per puddle, seed %d" % staff_seed)


## With the E key: take at the ear, pour where there is nothing else to do.
func test_take_and_pour_with_the_key() -> void:
	await _start()
	_player.global_position = _take.to_global(Vector3(0.75, 0, 0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
	await until(func() -> bool: return _suds.state == SudsBucket.State.FULL and not _suds.is_pulled(), 5.0)
	_player.global_position = _take.to_global(Vector3(0.55, 0, 0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
	await _hold_e(_take)
	check(Items.of(_player).has(SudsBucket.ITEM), "bucket in pocket")
	check(not _tip.can_perform() and not _take.can_perform(), "there is only one")
	await steps(200)
	check(_suds.chore == SudsBucket.Chore.NONE, "the cleaner does not fetch it back")
	var route := _on_route()
	_player.global_transform = route.translated(route.basis.z * 1.5)
	await steps(5)
	check(Reach.flat_distance(_suds._bucket.global_position, _player.global_position) < 1.0, "hangs from his hand")
	await _hold_e(_pour)
	check(not Items.of(_player).has(SudsBucket.ITEM), "empty")
	check(is_instance_valid(_suds.puddle), "there are suds")


func test_wrong_order() -> void:
	await _start()
	check(not _pour.can_perform(), "without a bucket there is nothing to pour")
	# Alarm with the board there: everyone walks carefully and nobody falls.
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "board stands")
	_alarm.ring()
	var slips := [0]
	_suds.puddle.person_slipped.connect(func(_who: Person) -> void: slips[0] += 1)
	await steps(60 * 25)
	check_equal(slips[0], 0, "nobody slips")
	check(_dead().is_empty(), "and everyone lives")
	check(not _plan.is_complete(), "no plan")
	# The attempt failed. Then everything is back, and it can be done again.
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 150.0), "bucket full again")
	check(_board.is_at_home(), "board back")
	check(_take.can_perform() and _board.can_perform(), "again is possible")
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.puddle.is_marked(), 60.0), "board stands again")


## Removing the board beforehand works too. Then he mops sooner.
func test_board_removed_beforehand() -> void:
	await _start()
	check(_board.perform(_player), "board gone")
	await _spill_on_route()
	check(await until(func() -> bool: return _suds.chore == SudsBucket.Chore.MOP, 70.0), "without a board he just mops")
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 60.0), "and fills")
	check(_board.is_at_home(), "there is a new board")


func test_without_cleaner_the_bucket_comes_back() -> void:
	await _start()
	_suds.cleaner.health.take_damage(INF, &"test")
	_tip.perform(_player)
	_player.global_position = Vector3(14, 0.05, 3)
	_suds.puddle.wipe(1.0)
	check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 40.0), "new bucket")
	check(_take.can_perform() and _tip.can_perform(), "usable")


func test_cleaner_dies_with_the_board() -> void:
	await _start()
	await _spill_on_route()
	check(await until(func() -> bool: return _board.carrier != null, 40.0), "he carries it")
	_suds.cleaner.health.take_damage(INF, &"test")
	await steps(3)
	check(_board.is_standing(), "it stays where he fell")


# --- Rules, without the floor ---

func _run_into(speed: float, with_sign: bool) -> Person:
	for child in stage.get_children():
		child.free()
	add_floor()
	var puddle: SudsPuddle = PUDDLE.instantiate()
	puddle.flow_time = 0.0
	stage.add_child(puddle)
	if with_sign:
		var model: Node3D = load("res://world/furniture/wet_floor_sign.tscn").instantiate()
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


func test_running_is_deadly_walking_is_not() -> void:
	check((await _run_into(2.7, false)).health.is_dead, "running it is a hit")
	var walker := await _run_into(2.3, false)
	check(not walker.health.is_dead and walker.global_position.x < -3.0, "hurry alone is not enough")
	for speed: float in [1.6, 2.7]:
		var careful := await _run_into(speed, true)
		check(not careful.health.is_dead and careful.look.action != CharacterLook.Action.SLIP, "with a board nothing is wrong")
		check(careful.global_position.x < -3.0, "and he just gets there")


func test_alarm_is_always_running() -> void:
	check(FireAlarm.WALK_SPEED * 0.93 > SudsPuddle.RUN_PACE, "even the slowest runs")
	check(PatchPanel.PACE * 1.07 < SudsPuddle.RUN_PACE, "whoever looks for his network does not")


func test_texts() -> void:
	for key: String in ["SPILL", "SIGN", "RUSH"]:
		check_equal(Texts.count("PLAN_SUDS_%s_HINT" % key), 3, "three hints per step")
		for part: String in ["NOTE", "COMMENT"]:
			check(Texts.has("PLAN_SUDS_%s_%s" % [key, part]), key + part)
	for key: String in ["SIGN_PLACED", "SIGN_MISSING", "SUDS_SLIP", "REPORT_SUDS"]:
		check(Texts.count(key) >= 2, key)
	check(Texts.has("METHOD_SUDS"), "name on the form")
