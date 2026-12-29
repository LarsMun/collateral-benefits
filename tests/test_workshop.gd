extends TestCase
## The handyman's workshop: forbidden area and the rejected gas spring.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
## In the workshop, right behind the door.
const INSIDE := Vector3(3.6, 0, 2.35)
const LOBBY := Vector3(-1.2, 0, 2.35)

var _level: Node3D
var _player: Consultant
var _log: Array[StringName] = []


func _ready() -> void:
	PeopleEvents.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	PeopleEvents.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))


func _load(player_at: Vector3) -> void:
	_level = FLOOR.instantiate()
	stage.add_child(_level)
	_player = _level.get_node("Player")
	_player.set_physics_process(false)
	_player.global_position = player_at
	await steps(5)
	_log.clear()


func _add_person(at: Vector3, looks_at: Vector3, job := StaffProfile.Job.EMPLOYEE) -> Watcher:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.rotation.y = atan2(at.x - looks_at.x, at.z - looks_at.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	stage.add_child(person)
	return Watcher.attach_to(person)


func _seconds(time: float) -> void:
	await steps(roundi(time * 60.0))


func _spring() -> TakeGasSpring:
	return _level.get_node("Rooms/Workshop/Furniture/Workbench/RejectedBin/TakeGasSpring")


func test_unseen_in_the_workshop_gives_nothing() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, LOBBY + Vector3.LEFT) # back to the door
	await _seconds(4.0)
	check_equal(watcher.suspicion, 0.0, "no suspicion")
	check(not watcher.has_warned and _log.is_empty(), "no warning or alarm")


func test_outside_the_workshop_is_not_suspicious() -> void:
	await _load(Vector3(1.0, 0, 2.6))
	var watcher := _add_person(LOBBY, _player.global_position)
	await _seconds(3.0)
	check(watcher.suspicion == 0.0 and not watcher.has_warned, "standing in front of the door is allowed")


func test_seen_through_the_door_gives_warning_then_alarm() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, INSIDE)
	await _seconds(1.0)
	check(watcher.suspicion > 0.4 and not watcher.has_warned, "suspicion rises (%.2f)" % watcher.suspicion)
	await _seconds(1.0)
	check(watcher.has_warned, "a warning after one and a half seconds")
	check(watcher.person.controller == watcher, "he stays and watches")
	await _seconds(3.0)
	check(_log.is_empty(), "no alarm yet")
	await _seconds(2.0)
	check(_log.has(&"alarmed"), "staying gives alarm")


func test_leaving_in_time_is_fine_and_coming_back_is_not() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, INSIDE)
	await _seconds(3.0)
	check(watcher.has_warned, "warned")
	_player.global_position = Vector3(1.2, 0, 2.8)
	await _seconds(1.0)
	check(_log.is_empty() and watcher.person.controller == null, "he is gone, so done")
	await _seconds(6.0)
	check(_log.is_empty(), "no alarm later either")
	_player.global_position = INSIDE
	await _seconds(1.0)
	check(_log.is_empty(), "first a look again")
	await _seconds(1.0)
	check(_log.has(&"alarmed"), "the second time alarm at once")


func test_wall_blocks_the_view() -> void:
	await _load(Vector3(5.2, 0, 1.6))
	var south := _add_person(Vector3(5.2, 0, 4.9), _player.global_position) # across the corridor
	var lobby := _add_person(Vector3(0.6, 0, 1.75), Vector3(5.2, 0, 1.0)) # next to the door
	_player.global_position = Vector3(4.2, 0, 0.6)
	await _seconds(3.0)
	check(south.suspicion == 0.0 and not south.has_warned, "not through the south wall")
	check(lobby.suspicion == 0.0 and not lobby.has_warned, "not through the door wall")


func test_guard_also_warns_first() -> void:
	await _load(INSIDE)
	var guard := _add_person(LOBBY, INSIDE, StaffProfile.Job.GUARD)
	await _seconds(3.0)
	check(guard.has_warned and _log.is_empty(), "first a warning")
	await _seconds(4.5)
	check(_log.has(&"raised"), "then the chase")


func test_fixed_spots_do_and_do_not_face_the_gas_spring() -> void:
	await _load(Vector3(3.0, 0, 0.75)) # at the bin
	var bench: Spot = _level.get_node("Rooms/Workshop/WorkshopBench")
	var rest: Spot = _level.get_node("Rooms/Workshop/WorkshopBreak")
	var seen := {}
	for spot: Spot in [bench, rest]:
		var offset := _spring().global_position - spot.global_position
		offset.y = 0.0
		seen[spot] = rad_to_deg((-spot.global_basis.z).angle_to(offset)) < Watcher.SIGHT_ANGLE / 2.0
	check(seen[bench], "at the workbench he sees the gas spring")
	check(not seen[rest], "on break he sits with his back to it")
	var watcher := _add_person(rest.global_position, rest.global_position - rest.global_basis.z)
	await _seconds(2.0)
	check(not watcher.has_warned, "behind his back the player can reach it")


func test_take_gas_spring_and_return() -> void:
	await _load(Vector3(3.2, 0, 0.75))
	var spring := _spring()
	check_equal(spring.label, "ACTION_TAKE_GAS_SPRING", "text")
	check(Reach.flat_distance(_player.global_position, spring.global_position) < Pencil.REACH
			and not Reach.is_blocked(_player, spring.global_position), "within reach")
	check(spring.model.visible and spring.can_be_done_by(_player), "it is there")
	_player.set_physics_process(true)
	Input.action_press("interact")
	await _seconds(1.0)
	Input.action_release("interact")
	check(Items.of(_player).has(&"gas_spring"), "the player has it")
	check(not spring.model.visible and not spring.can_perform(), "the bin is empty")
	_player.set_physics_process(false)
	_player.global_position = LOBBY
	await _seconds(1.5)
	check(not spring.model.visible, "while the player has it, no new one appears")
	Items.of(_player).remove(&"gas_spring")
	await _seconds(1.5)
	check(spring.model.visible and spring.can_perform(), "lost: there is one again")


func test_taking_in_sight_is_just_caught() -> void:
	await _load(INSIDE)
	_add_person(LOBBY, INSIDE)
	await steps(5)
	_spring().perform(_player)
	await steps(5)
	check(_log.has(&"alarmed"), "seen through the doorway counts for stealing too")


func test_notice_shown_while_you_are_there() -> void:
	await _load(LOBBY)
	var notice: RestrictedNotice = _level.find_children("*", "RestrictedNotice", true, false)[0]
	check(not notice.is_shown(), "not in the corridor")
	_player.global_position = INSIDE
	await _seconds(0.5)
	check(notice.is_shown() and notice.visible, "inside it is")


func test_reporting_a_fault_raises_no_suspicion() -> void:
	await _load(Vector3(1.0, 0, 2.6))
	var watcher := _add_person(LOBBY, _player.global_position)
	await steps(5)
	var report := FaultReport.new()
	stage.add_child(report)
	Events.sabotage_started.emit(report, _player)
	await _seconds(1.0)
	Events.sabotage_stopped.emit(report, _player)
	check(watcher.suspicion == 0.0 and _log.is_empty(), "anyone may see reporting")


func test_handyman_works_or_rests_in_the_workshop() -> void:
	await _load(LOBBY)
	var person: Person = PERSON.instantiate()
	person.position = Vector3(0, 0, 4.7)
	person.profile = StaffProfile.new()
	person.profile.job = StaffProfile.Job.HANDYMAN
	stage.add_child(person)
	var routine := HandymanRoutine.new()
	person.add_child(routine)
	await until(func() -> bool: return routine._has_paths(), 10.0)
	var job: Dictionary = HandymanRoutine.JOBS.filter(func(entry: Dictionary) -> bool: return entry["id"] == &"workshop")[0]
	var rests := 0
	for i in 300:
		var stop := routine._job_stop(job)
		check(stop != null and stop.seconds == 20.0, "he can go there")
		if stop != null and stop.spot.name == HandymanRoutine.REST_SPOT:
			rests += 1
	check(rests > 80 and rests < 160, "about 40%% with his back to it (%d of 300)" % rests)
