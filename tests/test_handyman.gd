extends TestCase
## The handyman: round, box, faults, and the wrench that is always within reach.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _staff: StaffSpawner
var _person: Person
var _routine: HandymanRoutine
var _player: Consultant


func _load_floor(staff_seed: int, alone := false) -> void:
	_level = FLOOR.instantiate()
	without_cutaway(_level)
	_level.set_script(null)
	stage.add_child(_level)
	_staff = StaffSpawner.new()
	_staff.staff_seed = staff_seed
	_staff.autostart = false
	_staff.staff = StaffLists.only(OFFICE_STAFF, [Roles.HANDYMAN]) if alone else OFFICE_STAFF
	_level.add_child(_staff)
	_staff.spawn()
	_find()
	await until(func() -> bool: return _routine._has_paths(), 10.0)


func _find() -> void:
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.role == Roles.HANDYMAN:
			_person = person
	_routine = Routine.of(_person) as HandymanRoutine
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)


func _box() -> Toolbox:
	return _routine.toolbox


func _is_working() -> bool:
	return _routine.task == HandymanRoutine.Task.JOB and _routine.state == Routine.State.BUSY


## Can the player reach the box from the lift, and take the wrench out?
func _check_wrench_within_reach(when: String) -> void:
	await steps(30)
	check(not _box().is_carried(), "%s: box is put down" % when)
	check(_box().has_wrench, "%s: wrench is inside" % when)
	var tool: StealTool = _box().get_node("StealTool")
	var map := _level.get_world_3d().navigation_map
	# The routes are baked in the background; on a fast run they may not be there yet.
	var reaches := func() -> bool:
		var route := NavigationServer3D.map_get_path(map, _player.global_position, _box().global_position, true)
		return not route.is_empty() and Reach.flat_distance(route[-1], _box().global_position) < 1.0
	check(await until(reaches, 2.0), "%s: player can reach the box at %s" % [when, _box().global_position])
	check(absf(_box().global_position.y) < 0.1, "%s: box is on the floor" % when)
	check(tool.can_be_done_by(_player), "%s: can be taken" % when)
	check(tool.perform(_player), "%s: taken" % when)
	check(Items.of(_player).has(&"wrench"), "%s: player has the wrench" % when)


func test_he_belongs_to_the_staff_and_is_never_a_target() -> void:
	await _load_floor(3)
	check(_routine != null, "own routine")
	check(_person.appearance.has_tool_gear, "belt and cap")
	check(_person.appearance.has_tool_gear, "with tool belt")
	for i in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var dossier := Dossier.create(_staff.profiles, rng, get_tree().get_nodes_in_group("spots"))
		check(dossier.target.role == Roles.EMPLOYEE, "target is an employee")
		check_equal(Dossier.matching(dossier.clues, _staff.profiles), [dossier.target], "clues point to one person")


func test_round_and_box() -> void:
	await _load_floor(1, true)
	var done: Array[StringName] = [_routine.activity]
	_routine.activity_changed.connect(func(id: StringName) -> void: done.append(id))
	var seconds := 0
	var jobs_seen := {}
	while seconds < 260 and done.count(&"lamp") < 2:
		await steps(60)
		seconds += 1
		if _is_working() and _routine._left < 10.0:
			jobs_seen[_routine.activity] = true
			var offset := _box().global_position - _person.global_position
			check(not _box().is_carried(), "%s: box is put down" % _routine.activity)
			check(offset.length() < 1.3, "%s: box nearby (%.1f)" % [_routine.activity, offset.length()])
			check(offset.normalized().dot(-_person.global_basis.z) < 0.1, "%s: with his back to it" % _routine.activity)
			check(not Items.of(_person).has(&"wrench"), "wrench is in the box, not on him")
		if _routine.activity == &"coffee":
			check(not _box().is_carried(), "coffee without box")
	print("Round: %d s, %s" % [seconds, done])
	var order := done.filter(func(id: StringName) -> bool: return id not in [&"fetch", &""])
	check_equal(order, [&"lamp", &"grate", &"server", &"fridge", &"workshop", &"toilets", &"coffee", &"lamp"] as Array[StringName], "fixed order")
	check_equal(jobs_seen.size(), 6, "all jobs seen")
	check(seconds > 130 and seconds < 195, "round takes %d s" % seconds)


func test_alone_often_enough() -> void:
	var good := 0
	for staff_seed in [1, 2, 3, 4]:
		# Three good seeds are enough, and a seed is good once it reaches ten seconds.
		if good >= 3:
			break
		await _load_floor(staff_seed)
		var alone := 0
		var longest := 0
		var room_name := ""
		for second in 175:
			if longest >= 10:
				break
			await steps(60)
			var room := Room.at(get_tree(), _person.global_position)
			var others := get_tree().get_nodes_in_group("staff").filter(func(other: Person) -> bool:
				return other != _person and Room.at(get_tree(), other.global_position) == room)
			alone = alone + 1 if room != null and others.is_empty() else 0
			if alone > longest:
				longest = alone
				room_name = room.name
		print("Seed %d: %d s alone, %s" % [staff_seed, longest, room_name])
		good += 1 if longest >= 10 else 0
		_level.free()
		await steps(2)
	check(good >= 3, "in %d of 4 seeds ten seconds alone" % good)


func test_steal_and_notice_later() -> void:
	await _load_floor(1, true)
	var missed := [0]
	_routine.wrench_missed.connect(func() -> void: missed[0] += 1)
	check(await until(_is_working, 10.0), "at work")
	var tool: StealTool = _box().get_node("StealTool")
	check(tool.perform(_player), "taken")
	check(Items.of(_player).has(&"wrench"), "player has it")
	check(not tool.can_perform(), "once")
	check(await until(func() -> bool: return _box().is_carried(), 30.0), "he picks up the box again")
	check_equal(missed[0], 0, "he notices nothing yet")
	check(not tool.can_perform(), "nothing can be taken from a carried box")
	check(await until(func() -> bool: return missed[0] == 1, 60.0), "at the next job he does")
	check_equal(_routine.activity, &"grate", "that is the next job")
	check(await until(func() -> bool: return _routine.activity == &"fridge" and _is_working(), 90.0), "he carries on")
	check_equal(missed[0], 1, "and complains about it once")


func test_report_a_fault() -> void:
	await _load_floor(2)
	for person: Person in get_tree().get_nodes_in_group("staff"):
		Watcher.attach_to(person)
	var alarmed := []
	var on_alarm := func(person: Person) -> void: alarmed.append(person)
	PeopleEvents.person_alarmed.connect(on_alarm)
	var performed := []
	var on_performed := func(sabotage: Sabotage, _actor: Node3D) -> void: performed.append(sabotage)
	Events.sabotage_performed.connect(on_performed)
	var reports := get_tree().get_nodes_in_group("fault_reports")
	check(reports.size() >= 3, "%d spots" % reports.size())
	for report: FaultReport in reports:
		check(_routine._place_near(report).is_finite(), "he can stand at %s" % report.where)
	# In the full office, with the real key, with someone looking straight at it.
	var report: FaultReport
	for each: FaultReport in reports:
		if each.where == "FAULT_AT_PRINTER":
			report = each
	var front := report.global_position + report.global_basis.z * 0.7
	pocket_pencil(_player, false)
	_player.global_position = Vector3(front.x, _player.global_position.y, front.z)
	var witness := _staff.profiles[0].person
	witness.take_control(report, 15)
	witness.sit_at(Transform3D(Basis.looking_at(front - (front + Vector3(-2, 0, 0))), Vector3(front.x - 2, 0, front.z)))
	await steps(10)
	check(Watcher.of(witness).can_see(_player), "the witness looks at it")
	check_equal(_player.pencil.prompt, Texts.one("ACTION_REPORT_FAULT"), "prompt")
	var highest := 0.0
	Input.action_press("interact")
	for i in 60:
		await steps(1)
		highest = maxf(highest, Watcher.of(witness).suspicion)
	Input.action_release("interact")
	PeopleEvents.person_alarmed.disconnect(on_alarm)
	Events.sabotage_performed.disconnect(on_performed)
	check(report.is_in_group(FaultReport.GROUP), "gemeld")
	check(highest < 0.2, "no suspicion to speak of (%.2f)" % highest)
	check(alarmed.is_empty() and performed.is_empty(), "nobody raises the alarm")
	for each: FaultReport in reports:
		check(not each.can_perform(), "cooldown applies everywhere")
	witness.release_control(report)
	var dismissed := []
	_routine.fault_dismissed.connect(func(node: Node3D) -> void: dismissed.append(node))
	check(await until(func() -> bool:
		return _routine.task == HandymanRoutine.Task.FAULT and _routine.state == Routine.State.BUSY, 60.0), "he comes")
	check(Reach.flat_distance(_person.global_position, report.global_position) < 1.7, "FAULT_AT_PRINTER")
	await steps(30)
	check(not _box().is_carried(), "box is put down")
	check(await until(func() -> bool: return dismissed == [report], 30.0), "and gives up")
	check(await until(_is_working, 60.0), "then his round again")
	check_equal(_routine.activity, &"lamp", "the interrupted job first")


func test_broken_machine_comes_first() -> void:
	await _load_floor(1, true)
	var copier: Node3D = _level.get_node("Rooms/CopyRoom/Furniture/Copier")
	copier.add_to_group("broken")
	check(await until(func() -> bool:
		return _routine.task == HandymanRoutine.Task.FAULT and _routine.state == Routine.State.BUSY, 60.0), "goes there")
	check_equal(Room.at(get_tree(), _person.global_position).name, &"CopyRoom", "right room")
	check(await until(func() -> bool: return _routine.activity == &"grate", 90.0), "one attempt, then on")
	check(copier.is_in_group("broken"), "still broken")


func test_unconscious_on_the_way_and_back() -> void:
	await _load_floor(1, true)
	check(await until(func() -> bool: return _routine.activity == &"grate" and _box().is_carried(), 40.0), "on the way with box")
	await steps(60)
	check(Items.of(_person).has(&"wrench"), "wrench in pocket")
	check(_person.knock_out(4.0), "neer")
	check(not Items.of(_person).has(&"wrench"), "no longer on him")
	var missed := [0]
	_routine.wrench_missed.connect(func() -> void: missed[0] += 1)
	await _check_wrench_within_reach("unconscious")
	check(await until(func() -> bool: return not _person.is_helpless(), 6.0), "comes round")
	check(await until(func() -> bool: return _box().is_carried(), 15.0), "takes his box")
	check_equal(missed[0], 1, "grumbles about the wrench")
	check(await until(_is_working, 60.0), "and carries on")


func test_death_by_whatever() -> void:
	for cause: StringName in [&"office_chair", &"electrocution", &"something_new"]:
		await _load_floor(1, true)
		await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
		await steps(randi_range(30, 300))
		_person.health.take_damage(INF, cause)
		_person.hide()
		_person.global_position.y = -200.0
		await _check_wrench_within_reach(cause)
		_level.free()
		await steps(2)


func test_death_during_a_job_and_body_removed() -> void:
	await _load_floor(1, true)
	check(await until(_is_working, 10.0), "at work")
	_person.health.take_damage(INF, &"cake")
	await _check_wrench_within_reach("during a job")
	_level.free()
	await steps(2)
	await _load_floor(1, true)
	await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
	await steps(60)
	var box := _box()
	_person.free()
	await steps(30)
	check(is_instance_valid(box) and box.has_wrench and not box.is_carried(), "box stays when he is gone")


func test_hidden_leaves_the_box_behind() -> void:
	await _load_floor(1, true)
	await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
	await steps(60)
	_person.is_hidden = true
	await _check_wrench_within_reach("hidden")


func test_through_the_window() -> void:
	await _slide_into(^"Floor/Rooms/OpenOffice/Interior/Shell/LooseWindow", "WindowAccident", Spot.Kind.WINDOW)


func test_in_the_copier() -> void:
	await _slide_into(^"Floor/Rooms/CopyRoom/Furniture/Copier", "CopierAccident", Spot.Kind.COPIER)


## He slips with the box in his hand into an armed accident.
func _slide_into(furniture: NodePath, accident_name: String, kind: Spot.Kind) -> void:
	var play := LEVEL.instantiate()
	without_cutaway(play)
	(play.get_node("Staff") as StaffSpawner).staff_seed = 11
	(play.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(play)
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 13, 10.0)
	_level = play.get_node("Floor")
	_find()
	_box().pick_up(_person)
	var accident: Accident = play.get_node(furniture).get_node(accident_name)
	accident.arm()
	var spot := Spot.of_kind(get_tree(), kind)[0]
	var toward := -spot.global_basis.z
	SudsPuddle.pour(play, spot.global_position - toward * 2.6, toward)
	await steps(70)
	_person.take_control(self, 15)
	_person.sit_at(spot.global_transform.translated(-toward * 4.2 + Vector3.UP * 0.1))
	_person.walk_to(spot.global_position)
	check(await until(func() -> bool: return _person.health.is_dead, 12.0), "ends up in it")
	check_equal(_person.health.last_cause, accident.cause, "right cause")
	await steps(300) # until nothing is left of him
	await _check_wrench_within_reach(accident_name)
