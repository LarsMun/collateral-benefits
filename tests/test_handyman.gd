extends TestCase
## De klusjesman: ronde, kist, storingen, en de sleutel die altijd te bereiken is.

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
	if alone:
		_staff.employee_count = 0
		_staff.cleaner_count = 0
		_staff.guard_count = 0
	_level.add_child(_staff)
	_staff.spawn()
	_find()
	await until(func() -> bool: return _routine._has_paths(), 10.0)


func _find() -> void:
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.job == StaffProfile.Job.HANDYMAN:
			_person = person
	_routine = Routine.of(_person) as HandymanRoutine
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)


func _box() -> Toolbox:
	return _routine.toolbox


func _is_working() -> bool:
	return _routine.task == HandymanRoutine.Task.JOB and _routine.state == Routine.State.BUSY


## Kan de speler vanaf de lift bij de kist, en de sleutel eruit pakken?
func _check_wrench_within_reach(when: String) -> void:
	await steps(30)
	check(not _box().is_carried(), "%s: kist staat neer" % when)
	check(_box().has_wrench, "%s: sleutel zit erin" % when)
	var tool: StealTool = _box().get_node("StealTool")
	var map := _level.get_world_3d().navigation_map
	# The routes are baked in the background; on a fast run they may not be there yet.
	var reaches := func() -> bool:
		var route := NavigationServer3D.map_get_path(map, _player.global_position, _box().global_position, true)
		return not route.is_empty() and Reach.flat_distance(route[-1], _box().global_position) < 1.0
	check(await until(reaches, 2.0), "%s: speler kan bij de kist op %s" % [when, _box().global_position])
	check(absf(_box().global_position.y) < 0.1, "%s: kist staat op de vloer" % when)
	check(tool.can_be_done_by(_player), "%s: te pakken" % when)
	check(tool.perform(_player), "%s: gepakt" % when)
	check(Items.of(_player).has(&"wrench"), "%s: speler heeft de sleutel" % when)


func test_hij_hoort_bij_het_personeel_en_is_nooit_doelwit() -> void:
	await _load_floor(3)
	check(_routine != null, "eigen dagritme")
	check(_person.appearance.has_tool_gear, "gordel en pet")
	check(_person.appearance.has_tool_gear, "met gereedschapsgordel")
	for i in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var dossier := Dossier.create(_staff.profiles, rng, get_tree().get_nodes_in_group("spots"))
		check(dossier.target.job == StaffProfile.Job.EMPLOYEE, "doelwit is een medewerker")
		check_equal(Dossier.matching(dossier.clues, _staff.profiles), [dossier.target], "aanwijzingen wijzen één persoon aan")


func test_ronde_en_kist() -> void:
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
			check(not _box().is_carried(), "%s: kist staat neer" % _routine.activity)
			check(offset.length() < 1.3, "%s: kist dichtbij (%.1f)" % [_routine.activity, offset.length()])
			check(offset.normalized().dot(-_person.global_basis.z) < 0.1, "%s: met zijn rug ernaartoe" % _routine.activity)
			check(not Items.of(_person).has(&"wrench"), "sleutel zit in de kist, niet bij hem")
		if _routine.activity == &"coffee":
			check(not _box().is_carried(), "koffie zonder kist")
	print("Ronde: %d s, %s" % [seconds, done])
	var order := done.filter(func(id: StringName) -> bool: return id not in [&"fetch", &""])
	check_equal(order, [&"lamp", &"grate", &"server", &"fridge", &"workshop", &"toilets", &"coffee", &"lamp"] as Array[StringName], "vaste volgorde")
	check_equal(jobs_seen.size(), 6, "alle klussen gezien")
	check(seconds > 130 and seconds < 195, "ronde duurt %d s" % seconds)


func test_vaak_genoeg_alleen() -> void:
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
			var room := OfficeRoom.at(get_tree(), _person.global_position)
			var others := get_tree().get_nodes_in_group("staff").filter(func(other: Person) -> bool:
				return other != _person and OfficeRoom.at(get_tree(), other.global_position) == room)
			alone = alone + 1 if room != null and others.is_empty() else 0
			if alone > longest:
				longest = alone
				room_name = room.name
		print("Seed %d: %d s alleen, %s" % [staff_seed, longest, room_name])
		good += 1 if longest >= 10 else 0
		_level.free()
		await steps(2)
	check(good >= 3, "in %d van 4 seeds tien seconden alleen" % good)


func test_stelen_en_later_merken() -> void:
	await _load_floor(1, true)
	var missed := [0]
	_routine.wrench_missed.connect(func() -> void: missed[0] += 1)
	check(await until(_is_working, 10.0), "aan het werk")
	var tool: StealTool = _box().get_node("StealTool")
	check(tool.perform(_player), "gepakt")
	check(Items.of(_player).has(&"wrench"), "speler heeft hem")
	check(not tool.can_perform(), "één keer")
	check(await until(func() -> bool: return _box().is_carried(), 30.0), "hij pakt de kist weer op")
	check_equal(missed[0], 0, "hij merkt nog niets")
	check(not tool.can_perform(), "uit een gedragen kist valt niets te pakken")
	check(await until(func() -> bool: return missed[0] == 1, 60.0), "bij de volgende klus wel")
	check_equal(_routine.activity, &"grate", "dat is de volgende klus")
	check(await until(func() -> bool: return _routine.activity == &"fridge" and _is_working(), 90.0), "hij gaat verder")
	check_equal(missed[0], 1, "en zeurt er één keer over")


func test_storing_melden() -> void:
	await _load_floor(2)
	for person: Person in get_tree().get_nodes_in_group("staff"):
		Watcher.attach_to(person)
	var alarmed := []
	var on_alarm := func(person: Person) -> void: alarmed.append(person)
	Events.person_alarmed.connect(on_alarm)
	var performed := []
	var on_performed := func(sabotage: Sabotage, _actor: Node3D) -> void: performed.append(sabotage)
	Events.sabotage_performed.connect(on_performed)
	var reports := get_tree().get_nodes_in_group("fault_reports")
	check(reports.size() >= 3, "%d plekken" % reports.size())
	for report: FaultReport in reports:
		check(_routine._place_near(report).is_finite(), "hij kan staan bij %s" % report.where)
	# In het volle kantoor, met de echte toets, met iemand die er recht op kijkt.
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
	check(Watcher.of(witness).can_see(_player), "de getuige kijkt ernaar")
	check_equal(_player.pencil.prompt, Texts.one("ACTION_REPORT_FAULT"), "prompt")
	var highest := 0.0
	Input.action_press("interact")
	for i in 60:
		await steps(1)
		highest = maxf(highest, Watcher.of(witness).suspicion)
	Input.action_release("interact")
	Events.person_alarmed.disconnect(on_alarm)
	Events.sabotage_performed.disconnect(on_performed)
	check(report.is_in_group(FaultReport.GROUP), "gemeld")
	check(highest < 0.2, "geen verdenking van betekenis (%.2f)" % highest)
	check(alarmed.is_empty() and performed.is_empty(), "niemand slaat alarm")
	for each: FaultReport in reports:
		check(not each.can_perform(), "afkoeltijd geldt overal")
	witness.release_control(report)
	var dismissed := []
	_routine.fault_dismissed.connect(func(node: Node3D) -> void: dismissed.append(node))
	check(await until(func() -> bool:
		return _routine.task == HandymanRoutine.Task.FAULT and _routine.state == Routine.State.BUSY, 60.0), "hij komt")
	check(Reach.flat_distance(_person.global_position, report.global_position) < 1.7, "FAULT_AT_PRINTER")
	await steps(30)
	check(not _box().is_carried(), "kist staat neer")
	check(await until(func() -> bool: return dismissed == [report], 30.0), "en geeft het op")
	check(await until(_is_working, 60.0), "daarna weer zijn ronde")
	check_equal(_routine.activity, &"lamp", "de onderbroken klus eerst")


func test_kapot_apparaat_gaat_voor() -> void:
	await _load_floor(1, true)
	var copier: Node3D = _level.get_node("Rooms/Kopieerruimte/Furniture/Copier")
	copier.add_to_group("broken")
	check(await until(func() -> bool:
		return _routine.task == HandymanRoutine.Task.FAULT and _routine.state == Routine.State.BUSY, 60.0), "gaat erheen")
	check_equal(OfficeRoom.at(get_tree(), _person.global_position).name, &"Kopieerruimte", "juiste ruimte")
	check(await until(func() -> bool: return _routine.activity == &"grate", 90.0), "één poging, dan verder")
	check(copier.is_in_group("broken"), "nog steeds kapot")


func test_bewusteloos_onderweg_en_weer_bij() -> void:
	await _load_floor(1, true)
	check(await until(func() -> bool: return _routine.activity == &"grate" and _box().is_carried(), 40.0), "onderweg met kist")
	await steps(60)
	check(Items.of(_person).has(&"wrench"), "sleutel op zak")
	check(_person.knock_out(4.0), "neer")
	check(not Items.of(_person).has(&"wrench"), "niet meer bij hem")
	var missed := [0]
	_routine.wrench_missed.connect(func() -> void: missed[0] += 1)
	await _check_wrench_within_reach("bewusteloos")
	check(await until(func() -> bool: return not _person.is_helpless(), 6.0), "komt bij")
	check(await until(func() -> bool: return _box().is_carried(), 15.0), "pakt zijn kist")
	check_equal(missed[0], 1, "moppert over de sleutel")
	check(await until(_is_working, 60.0), "en gaat verder")


func test_dood_door_wat_dan_ook() -> void:
	for cause: StringName in [&"office_chair", &"electrocution", &"iets_nieuws"]:
		await _load_floor(1, true)
		await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
		await steps(randi_range(30, 300))
		_person.health.take_damage(INF, cause)
		_person.hide()
		_person.global_position.y = -200.0
		await _check_wrench_within_reach(cause)
		_level.free()
		await steps(2)


func test_dood_tijdens_een_klus_en_lichaam_verwijderd() -> void:
	await _load_floor(1, true)
	check(await until(_is_working, 10.0), "aan het werk")
	_person.health.take_damage(INF, &"cake")
	await _check_wrench_within_reach("tijdens een klus")
	_level.free()
	await steps(2)
	await _load_floor(1, true)
	await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
	await steps(60)
	var box := _box()
	_person.free()
	await steps(30)
	check(is_instance_valid(box) and box.has_wrench and not box.is_carried(), "kist blijft als hij weg is")


func test_verstopt_laat_de_kist_achter() -> void:
	await _load_floor(1, true)
	await until(func() -> bool: return _box().is_carried() and _person.is_walking, 40.0)
	await steps(60)
	_person.is_hidden = true
	await _check_wrench_within_reach("verstopt")


func test_door_het_raam() -> void:
	await _slide_into(^"Floor/Rooms/Kantoortuin/OpenOffice/Shell/LooseWindow", "WindowAccident", Spot.Kind.WINDOW)


func test_in_het_kopieerapparaat() -> void:
	await _slide_into(^"Floor/Rooms/Kopieerruimte/Furniture/Copier", "CopierAccident", Spot.Kind.COPIER)


## Hij glijdt met de kist in zijn hand in een scherp ongeval.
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
	check(await until(func() -> bool: return _person.health.is_dead, 12.0), "belandt erin")
	check_equal(_person.health.last_cause, accident.cause, "juiste oorzaak")
	await steps(300) # tot er van hem niets meer over is
	await _check_wrench_within_reach(accident_name)
