extends TestCase
## The computer as a puzzle: number, disconnect, strip cable, plug in himself.

const LEVEL := preload("res://office/play_office.tscn")
const LAST_DESK := 0
const FIRST_DESK := 9
## As Consultant walks.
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
	# Out of sight: this is not about getting caught.
	_player.global_position = Vector3(0, 0.05, 2.4)
	_panel = _level.get_node("PatchPanel")
	_desk = get_tree().get_nodes_in_group("workstations")[index]
	_accident = _desk.get_node("ComputerAccident")
	_sabotage = _accident.get_node("Sabotage")
	_victim = _panel.owner_of(_desk)


func _unplug() -> void:
	(_desk.get_node("NetworkLabel") as NetworkLabel).perform(_player)
	check(_panel.perform(_player), "disconnected")


func _plan() -> AccidentPlan:
	for each in _round.plans:
		if each.cause == &"computer":
			return each
	return null


func _screen_on() -> bool:
	return (_desk.get_node("Computer/Screen") as Node3D).visible


func _is_normal() -> bool:
	return _panel.offline == null and _panel.victim == null and _accident.is_powered and _screen_on()


func test_whole_chain() -> void:
	await _start()
	var plan := _plan()
	check_equal(plan.steps.size(), 3, "three steps")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_LIVE"), "first it is live")
	check(not _sabotage.can_be_done_by(_player), "stripping without disconnecting is not possible")
	_unplug()
	check(not _screen_on(), "screen off")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_OCCUPIED"), "he is still sitting there")
	check(await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0), "he stands up")
	await steps(15)
	check_equal(plan.done_count(), 2, "two steps")
	var colleagues := not EmptyRoom.is_deserted(_desk)
	check(colleagues, "there are still colleagues, and that is allowed")
	_sabotage.perform(_player)
	await steps(15)
	check(plan.is_complete(), "plan complete")
	var activities: Array[StringName] = []
	Routine.of(_victim).activity_changed.connect(func(id: StringName) -> void: activities.append(id))
	var room := Room.at(get_tree(), _panel.stand_point())
	check(await until(func() -> bool: return room.contains(_victim.global_position), 40.0), "walks to the server room")
	check(await until(func() -> bool: return _victim.is_seated, 60.0), "sits down again")
	check(not _accident.is_powered and _accident.phase == Accident.Phase.ARMED, "still without power nothing happens")
	check(await until(func() -> bool: return _accident.is_powered, 3.0), "plugs himself in")
	check(_screen_on() and not _victim.health.is_dead, "screen on again")
	check(activities.all(func(id: StringName) -> bool: return id == &""), "without detour (%s)" % [activities])
	check(await until(func() -> bool: return _victim.health.is_dead, 14.0), "and then it goes wrong")
	check_equal(_victim.health.last_cause, &"computer", "by the computer")
	check(not _victim.was_attacked(), "an accident")
	await steps(200)
	check(_is_normal() or _accident.phase == Accident.Phase.DONE, "everything is cleaned up")
	check(_panel.offline == null, "the patch panel is free again")


## With the E key, from the side of the chair: the chair must not be in the way.
func test_stripping_with_the_key() -> void:
	await _start()
	pocket_pencil(_player, false)
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	_unplug()
	await steps(150)
	_player.global_position = _desk.to_global(Vector3(0.5, 0.05, 1.15))
	await steps(5)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_COMPUTER"), "the cable is next")
	Input.action_press("interact")
	check(await until(func() -> bool: return _sabotage.is_done, 4.0), "stripped")
	Input.action_release("interact")


func test_too_late_then_again() -> void:
	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel.offline == null, 80.0), "he is back")
	check(_is_normal(), "everything normal again")
	check(_victim.is_seated and Routine.of(_victim).activity == Routine.WORK, "and at work")
	check_equal(_sabotage.blocked_reason(_player), Texts.one("BLOCKED_LIVE"), "too late")
	await steps(300)
	check(not _victim.health.is_dead, "nothing happened")
	check(_panel.can_be_done_by(_player), "trying again is possible")
	_unplug()
	check(await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0), "and then it still works")


## Away from the patch panel to the desk, the way the player walks it.
func _route_length() -> float:
	var map := stage.get_viewport().find_world_3d().navigation_map
	var from := NavigationServer3D.map_get_closest_point(map, _panel.stand_point())
	var path := NavigationServer3D.map_get_path(map, from, _desk.to_global(Vector3(0.9, 0, 0.9)), true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	return length


func test_time_is_tight_but_feasible() -> void:
	for index: int in [LAST_DESK, FIRST_DESK]:
		for starts_near: bool in [false, true]:
			await _start(index)
			var length := _route_length()
			var needed := length / (WALK * Consultant.HURRY) + _sabotage.work_time
			if starts_near: # the worst case: he was already walking there
				_victim.take_control(self, 5)
				_victim.stand_up()
				await steps(60)
				_victim.global_position = _victim.nearest_walkable(_panel.stand_point())
				await steps(3)
			_unplug()
			await until(func() -> bool: return _sabotage.can_be_done_by(_player), 5.0)
			var window := [0.0]
			check(await until(func() -> bool:
				window[0] += 1.0 / Engine.physics_ticks_per_second
				return not _sabotage.can_be_done_by(_player), 90.0), "he comes back")
			var text := "desk %d, %.0f m, near %s: free %.1f s, fast %.1f s, walking %.1f s" \
					% [index + 1, length, starts_near, window[0], needed, length / WALK + _sabotage.work_time]
			print("        ", text)
			check(window[0] > needed + 6.0, "feasible: " + text)
			check(window[0] < needed + 36.0, "not too generous: " + text)


func test_dead_or_unconscious_on_the_way() -> void:
	await _start()
	_unplug()
	await steps(240)
	_victim.health.take_damage(INF, &"pencil")
	check(await until(_is_normal, 3.0), "dead on the way there")

	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "on the way back")
	var speed: float = _panel._return._normal_speed
	await steps(60)
	_victim.knock_out(4.0)
	await steps(120)
	check(not _accident.is_powered, "waits until he comes round")
	check(await until(_is_normal, 60.0), "then he plugs in")
	check(is_equal_approx(_victim.walk_speed, speed), "normal pace back")

	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "on the way back")
	await steps(60)
	_victim.health.take_damage(INF, &"pencil")
	check(await until(_is_normal, 3.0), "dead on the way back")


func test_fire_alarm_and_cake_break_nothing() -> void:
	await _start()
	_unplug()
	await steps(300)
	check(not Routine.of(_victim).invite(_victim.global_position, 0.0), "no cake on the way")
	for melder: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		if melder is AlarmSabotage:
			melder.perform(_player)
			break
	check(await until(func() -> bool: return _victim.controller is Gathering and _victim.controller != _panel._visit, 5.0), "alarm comes first")
	check(await until(_is_normal, 180.0), "then it sorts itself out")
	check(not _victim.health.is_dead, "he is still alive")


func test_broken_workstation_on_the_way() -> void:
	await _start()
	_unplug()
	check(await until(func() -> bool: return _panel._return.is_active(), 60.0), "on the way back")
	_desk.get_node("Chair").add_to_group("broken")
	check(await until(_is_normal, 3.0), "then not")
	check(_victim.controller is Routine or _victim.controller == null, "back to his routine")
