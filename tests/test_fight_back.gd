extends TestCase
## What the staff do back: reactions to violence, throws, the guard with his
## baton, reinforcements, blood and nerves.

const PERSON := preload("res://people/person.tscn")
const CONSULTANT := preload("res://player/consultant.tscn")
const LEVEL := preload("res://office/play_office.tscn")

var _player: Consultant
var _raised: int = 0


func _ready() -> void:
	PeopleEvents.alarm_raised.connect(func(_p: Person) -> void: _raised += 1)


# --- Helpers ---

func _setup(player_at := Vector3.ZERO) -> void:
	_raised = 0
	add_floor(80.0)
	var region := NavigationRegion3D.new()
	var routes := NavigationMesh.new()
	routes.vertices = PackedVector3Array([Vector3(-39, 0.5, -39), Vector3(39, 0.5, -39),
			Vector3(39, 0.5, 39), Vector3(-39, 0.5, 39)])
	routes.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = routes
	stage.add_child(region)
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(), false)
	_player = CONSULTANT.instantiate()
	_player.position = player_at
	stage.add_child(_player)
	_player.set_physics_process(false)
	await steps(5)


## Someone looking at the player.
func _person(at: Vector3, job := StaffProfile.Job.EMPLOYEE,
		personality := StaffProfile.Personality.NONE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	var offset := _player.position - at
	person.rotation.y = atan2(-offset.x, -offset.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	person.profile.personality = personality
	stage.add_child(person)
	Watcher.attach_to(person)
	Fighter.attach_to(person)
	return person


func _stab(victim: Person, damage: float = 20.0) -> void:
	victim.receive_blow(Blow.make(_player, &"pencil", victim.global_position + Vector3.UP * 1.3,
			victim.global_position - _player.global_position, damage))


func _spot(kind: Spot.Kind, at: Vector3) -> void:
	var spot := Spot.new()
	spot.kind = kind
	spot.position = at
	stage.add_child(spot)


## Fixes the reaction, independent of chance.
func _force(person: Person, reaction: Fighter.Reaction, turns: int = 1) -> void:
	var fighter := Fighter.of(person)
	person.take_control(fighter, Fighter.PRIORITY)
	fighter._react(reaction)
	fighter._turns_left = turns


# --- Reactions ---

func test_every_reaction_occurs() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	var worrier := _person(Vector3(2, 0, 4), StaffProfile.Job.EMPLOYEE, StaffProfile.Personality.PANICKER)
	var seen := {}
	var fled := 0
	for i in 60:
		seed(i)
		seen[Fighter.of(person).choose()] = true
		if Fighter.of(worrier).choose() == Fighter.Reaction.FLEE:
			fled += 1
	check_equal(seen.size(), 5, "five different reactions")
	check(fled > 45, "the panicker almost always flees (%d of 60)" % fled)


func test_surviving_a_blow_staggers_and_reacts() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 1.2))
	await steps(3)
	_stab(person)
	check(person.is_staggering(), "briefly thrown off")
	check(person.controller == person, "nobody else controls him")
	check(await until(func() -> bool: return not person.is_staggering(), 1.0), "that is brief")
	check(await until(func() -> bool:
		return Fighter.of(person).state > Fighter.State.SHOCKED or Watcher.of(person)._is_busy(), 3.0), "and then does something")


func test_only_who_sees_it_reacts() -> void:
	await _setup()
	var victim := _person(Vector3(0, 0, 1.2))
	var near := _person(Vector3(0, 0, 5))
	var turned := _person(Vector3(0, 0, -6))
	turned.rotation.y += PI
	await steps(3)
	_stab(victim)
	check(Fighter.of(near).is_active(), "sees it happen")
	check(not Fighter.of(turned).is_active(), "has his back to it")


func test_death_by_a_blow() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 1.2))
	_stab(person, 200.0)
	check(person.health.is_dead and person.was_attacked(), "dead from an attack")
	await steps(30)
	check(not Fighter.of(person).is_active(), "the dead do not fight")


func test_never_a_swarm() -> void:
	for round_seed: int in [1, 2, 3]:
		seed(round_seed)
		await _setup()
		var people: Array[Person] = []
		for i in 9:
			people.append(_person(Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 9.0) * (3.0 + i % 3)))
			Fighter.of(people[i]).nerve = 5.0
		for i in 2:
			_person(Vector3(8 + i, 0, 8), StaffProfile.Job.GUARD)
		await steps(3)
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		var most := {Fighter.CLOSE: 0, Fighter.THROWERS: 0}
		for i in 20 * 60:
			if i % 240 == 0:
				for person in people:
					Fighter.of(person).see_blow(person, Blow.make(_player, &"pencil", Vector3.ZERO, Vector3.FORWARD))
			for role: StringName in most:
				most[role] = maxi(most[role], get_tree().get_nodes_in_group(role).size())
			var striking := get_tree().get_nodes_in_group("people").filter(func(person: Person) -> bool:
				var duty := Watcher.of(person) as GuardDuty
				return Fighter.of(person).state == Fighter.State.STRIKE or duty != null and duty.state == GuardDuty.State.STRIKE)
			if striking.size() > 2:
				check(false, "%d strike at once" % striking.size())
				break
			await get_tree().physics_frame
		check_equal(most[Fighter.CLOSE], 2, "two close by, seed %d" % round_seed)
		check_equal(most[Fighter.THROWERS], 2, "two throwers, seed %d" % round_seed)
		check(_player.health.current < 1e6, "and they hit him")
		for child in stage.get_children():
			child.free()


# --- Throwing ---

func test_throw_hits_who_stands_still_and_misses_who_steps_aside() -> void:
	await _setup()
	var hits := {false: 0, true: 0}
	for steps_aside: bool in [false, true]:
		for i in 12:
			seed(i)
			_player.global_position = Vector3.ZERO
			_player.health.current = 100.0
			var item := ThrownItem.make(stage, (i % 6) as ThrownItem.Kind, Vector3(0.3, 1.6, 3.2 + 0.4 * i))
			item.throw_at(Vector3.UP * Fighter.CHEST, stage)
			for j in 70:
				if steps_aside:
					_player.global_position.x += 1.8 / 60.0
				await get_tree().physics_frame
			hits[steps_aside] += 1 if _player.health.current < 100.0 else 0
			check(is_instance_valid(item) and not item.is_flying, "then just lies on the floor")
	check(hits[false] >= 10, "standing still is a hit (%d of 12)" % hits[false])
	check(hits[true] <= 2, "stepping aside is a miss (%d of 12)" % hits[true])


func test_throwing_colleague() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 5))
	seed(5)
	_force(person, Fighter.Reaction.THROW)
	check(await until(func() -> bool: return Fighter.of(person).state == Fighter.State.AIM, 4.0), "winds up")
	var since := Engine.get_physics_frames()
	check(Fighter.of(person).item != null, "with something in his hand")
	check(await until(func() -> bool: return Fighter.of(person).state == Fighter.State.RECOVER, 2.0), "throws")
	var wind_up := (Engine.get_physics_frames() - since) / 60.0
	check(wind_up > 0.45 and wind_up < 0.9, "wind-up was %.2f s" % wind_up)
	check(await until(func() -> bool: return _player.health.current < 100.0, 2.0), "hit")
	check_equal(_player.health.last_cause, &"thrown", "cause")
	await steps(120)
	var item: ThrownItem = get_tree().get_first_node_in_group(ThrownItem.GROUP)
	check(item.global_position.y < 0.5 and item.holder == null, "lies on the floor")
	item.hold_by(person)
	await steps(3)
	check(item.global_position.y > 0.6, "and can be picked up again")


## As when the player bats it back: he becomes the sender of the blow himself.
func test_batted_back_throw_hits_a_colleague() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	person.receive_blow(Blow.make(_player, &"thrown", person.global_position + Vector3.UP, Vector3.BACK))
	check_equal(person.health.current, 66.0, "hits the thrower")
	check(Fighter.of(person).is_active(), "and he is not happy about it")


# --- Hitting ---

func test_colleague_hits_up_close() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 3))
	_force(person, Fighter.Reaction.HIT)
	check(await until(func() -> bool: return _player.health.current < 100.0, 6.0), "hit")
	check_equal(_player.health.last_cause, &"fist", "cause")
	check_equal(_player.health.current, 66.0, "a normal blow")


func _heavy_swing(steps_aside: bool) -> Person:
	await _setup()
	var guard := _person(Vector3(0, 0, 1.1), StaffProfile.Job.GUARD)
	var duty := Watcher.of(guard) as GuardDuty
	duty._until_heavy = 0
	duty.send_to(_player.global_position)
	check(await until(func() -> bool: return duty.is_winding_up_heavy(), 3.0), "swings far back")
	var since := Engine.get_physics_frames()
	while duty.is_winding_up_heavy():
		if steps_aside and Engine.get_physics_frames() - since > 24:
			_player.global_position.x += 1.8 / 60.0
		await get_tree().physics_frame
	var wind_up := (Engine.get_physics_frames() - since) / 60.0
	check(wind_up > 0.7 and wind_up < 1.0, "wind-up was %.2f s" % wind_up)
	return guard


func test_heavy_blow_is_deadly() -> void:
	var _guard := await _heavy_swing(false)
	check(_player.health.is_dead, "in one go")
	check_equal(_player.health.last_cause, &"baton", "by the baton")


func test_heavy_blow_can_be_dodged() -> void:
	var guard := await _heavy_swing(true)
	check(not _player.health.is_dead, "stepping aside is a miss")
	check(guard.is_off_balance, "he is off balance")
	_stab(guard, 34.0)
	check_equal(guard.health.current, GuardDuty.HEALTH - 68.0, "that lands double")
	await steps(90)
	check(not guard.is_off_balance, "and recovers")
	check((Watcher.of(guard) as GuardDuty).is_active(), "he does not give up")


func test_guard_takes_four_stabs() -> void:
	await _setup()
	var guard := _person(Vector3(0, 0, 1.1), StaffProfile.Job.GUARD)
	for i in 4:
		check(not guard.health.is_dead, "still alive after %d" % i)
		guard.is_off_balance = false
		_stab(guard, 55.0)
		if i == 0:
			await steps(40)
			check_equal(_raised, 1, "he raises the alarm")
			check((Watcher.of(guard) as GuardDuty).is_active(), "and fights back")
	check(guard.health.is_dead, "four is enough")


func test_who_sees_an_attack_fights_not_only_reports() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	var guard := _person(Vector3(3, 0, 4), StaffProfile.Job.GUARD)
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(Fighter.of(person).is_active(), "the colleague chooses what he does")
	check((Watcher.of(guard) as GuardDuty).is_active(), "the guard comes")


func test_guard_strikes_and_stops_when_done() -> void:
	seed(2)
	await _setup()
	var guard := _person(Vector3(0, 0, 9), StaffProfile.Job.GUARD)
	PeopleEvents.alarm_raised.emit(null)
	check(await until(func() -> bool: return _player.health.is_dead, 25.0), "the player goes down")
	check(await until(func() -> bool: return guard.controller == null, 3.0), "guard free again")
	check_equal(guard.walk_speed, 1.6, "at normal speed")


# --- Blood and nerves ---

func test_blood_is_found_reported_and_cleaned() -> void:
	seed(3)
	await _setup(Vector3(-20, 0, -20))
	var nerves := Nerves.new()
	stage.add_child(nerves)
	_spot(Spot.Kind.GUARD, Vector3(10, 0, 0))
	for i in 3:
		Stain.add(stage, Vector3(0, 0, 3 + i * 1.5), 0.6).add_child(MeshInstance3D.new())
	var finder := _person(Vector3(0, 0, 0))
	finder.rotation.y = PI
	check(await until(func() -> bool: return Watcher.of(finder)._blood != null, 2.0), "is startled")
	check(nerves.value > 0.3, "tension rises")
	var cleaner := _person(Vector3(-6, 0, 0), StaffProfile.Job.CLEANER)
	BloodDuty.attach_to(cleaner)
	# Now and then someone shrugs it off; then he will find fresh blood soon.
	var extra := 0
	while extra < 4:
		await until(func() -> bool: return _raised > 0 or finder.controller == null, 40.0)
		if _raised > 0:
			break
		extra += 1
		Stain.add(stage, finder.global_position - finder.global_basis.z * 2.0, 0.6)
		await steps(60)
	check(_raised > 0, "security called")
	check(await until(func() -> bool:
		return not get_tree().get_nodes_in_group("stains").any(func(stain: Stain) -> bool: return stain.has_meta(&"found")),
		60.0), "all found blood is gone")
	check(get_tree().get_nodes_in_group("stains").size() <= extra, "at most what nobody saw remains")
	check(await until(func() -> bool: return cleaner.controller == null, 5.0), "cleaner free again")


func test_blood_from_an_accident_is_not_suspicious() -> void:
	await _setup(Vector3(-20, 0, -20))
	Stain.add(stage, Vector3(0, 0, 3), 0.6, false)
	var person := _person(Vector3(0, 0, 0))
	person.rotation.y = PI
	await steps(90)
	check(person.controller == null, "he shrugs it off")


func test_nerves_rise_and_fall() -> void:
	await _setup()
	var nerves := Nerves.new()
	stage.add_child(nerves)
	for i in 9:
		Nerves.raise(get_tree(), 0.25, Nerves.ACCIDENT_LIMIT)
	await steps(2)
	check_equal(nerves.level(), 1, "ordinary accidents: at most 1")
	Nerves.raise(get_tree(), 1.0)
	await steps(2)
	check_equal(nerves.level(), 2, "plus a murder")
	Nerves.raise(get_tree(), 5.0)
	await steps(2)
	check_equal(nerves.level(), 3, "panic")
	check(nerves.value <= 3.0, "no more than 3")
	nerves.value = 2.0
	await steps(2)
	check_equal(nerves.level(), 2, "drops again")
	await steps(60)
	check(nerves.value < 2.0 and nerves.value > 1.9, "but slowly")


# --- On the floor ---

func _start(staff_seed: int) -> OfficeRound:
	_raised = 0
	var level: Node3D = LEVEL.instantiate()
	without_cutaway(level)
	(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(level.get_node("Assignment") as Assignment).random_seed = staff_seed
	stage.add_child(level)
	var office_round: OfficeRound = level.get_node("Round")
	await until(func() -> bool: return office_round.assignment.dossier != null, 10.0)
	_player = level.get_node("Floor/Player")
	pocket_pencil(_player)
	await until(func() -> bool:
		return not NavigationServer3D.map_get_path(level.get_world_3d().navigation_map,
				Vector3(-16, 0, -7), Vector3(17, 0, 4), true).is_empty(), 10.0)
	return office_round


func test_reinforcements_come_and_are_limited() -> void:
	var office_round := await _start(4)
	var backup: Reinforcements = office_round.get_node("Reinforcements")
	_player.health.max_health = 1e6
	_player.health.current = 1e6
	for i in 4:
		for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
			duty.send_to(_player.global_position)
		PeopleEvents.alarm_raised.emit(null)
		if i == 0:
			check(backup.is_coming(), "on the way")
			await steps(19 * 60)
			check_equal(backup.guards().size(), 1, "not yet")
		# The alarm continues as long as they see him.
		for j in 13 * 60 if i == 0 else 31 * 60:
			if j % 120 == 0:
				for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
					if not duty.is_active():
						duty.send_to(_player.global_position)
			await get_tree().physics_frame
		check_equal(backup.guards().size(), mini(2 + i, 3), "guards after alarm %d" % (i + 1))
	check_equal(get_tree().get_nodes_in_group("staff").size(), 13, "they do not count as staff")


func test_death_by_the_guard_on_the_form() -> void:
	var office_round := await _start(4)
	_player.receive_blow(Blow.make(null, &"baton", Vector3.ZERO, Vector3.FORWARD, 100.0))
	check(office_round.is_over, "round over")
	var body: String = office_round.get_parent().get_node("Hud")._end_body.text
	check(Texts.all("END_BEATEN").any(func(line: String) -> bool: return body.contains(line)), "own text: " + body)
	for cause: StringName in [&"fist", &"baton"]:
		check(OfficeRound.method(cause) != Texts.one("METHOD_UNKNOWN"), "method %s" % cause)


## Twice a bloodbath of a few seconds, then three minutes of watching.
func test_nobody_gets_stuck() -> void:
	for staff_seed: int in [7, 21]:
		seed(staff_seed)
		var office_round := await _start(staff_seed)
		var nerves := Nerves.in_tree(get_tree())
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		_player.set_physics_process(false)
		_player.global_position = Vector3(-8, 0, -10.6)
		var staff := get_tree().get_nodes_in_group("staff")
		var reactions := {}
		for i in 5:
			await steps(150)
			var victims := staff.filter(func(person: Person) -> bool:
				# If the target falls, the round is won and nobody fights any more.
				return not person.is_helpless() and person != office_round.assignment.dossier.target.person \
						and Watcher.of(person)._in_same_room(_player))
			if victims.is_empty():
				continue
			var victim: Person = victims.pick_random()
			_stab(victim, 200.0 if i % 2 == 0 else 20.0)
			Stain.add(office_round.get_parent(), victim.global_position, 0.5)
			for person: Person in staff:
				if Fighter.of(person).is_active():
					reactions[Fighter.of(person).reaction] = true
		check(nerves.value > 0.5, "nerves risen")
		check(reactions.size() >= 2, "different reactions, got %s" % [reactions.keys()])
		_player.global_position = Vector3(-17, 0, 2) # smoking balcony
		_player.is_untouchable = true
		var last := {}
		var still := {}
		for second in 180:
			await steps(60)
			for person: Person in staff:
				if person.is_helpless():
					continue
				var moved: bool = person.global_position.distance_to(last.get(person, Vector3.INF)) > 0.2
				last[person] = person.global_position
				# Standing still is fine, unless he should be walking or is still fighting.
				var stuck: bool = not moved and (person.is_walking or Fighter.of(person).is_active())
				still[person] = still.get(person, 0) + 1 if stuck else 0
				if still[person] == 12:
					check(false, "%s is stuck (seed %d, after %d s): %s at %s" % [person.display_name, staff_seed,
							second, person.controller, person.global_position])
		for person: Person in staff:
			if not person.is_helpless():
				check(not Fighter.of(person).is_active(), "nobody is fighting any more")
				check(person.controller != null, "%s is doing something again" % person.display_name)
		check(not GuardDuty.any_active(get_tree()), "security calm again")
		check(get_tree().get_nodes_in_group(Fighter.CLOSE).is_empty(), "no places taken")
		stage.get_child(0).free()
		await steps(3)


# --- Who knows who did it? ---

## A body far away from the player, and a guard who finds it.
func _found_body() -> Person:
	await _setup(Vector3(0, 0, -6))
	var body := _person(Vector3(0, 0, 6))
	await steps(2)
	_stab(body, 200.0)
	var guard := _person(Vector3(4, 0, 6), StaffProfile.Job.GUARD)
	guard.rotation.y = PI / 2.0
	check(await until(func() -> bool: return Watcher.of(guard)._is_busy(), 4.0), "he finds the body")
	return guard


func test_who_finds_a_body_does_not_know_the_culprit() -> void:
	var guard: Person = await _found_body()
	var duty := Watcher.of(guard) as GuardDuty
	check(not duty.knows_culprit, "does not know")
	_player.global_position = guard.global_position - guard.global_basis.z * 3.0
	for i in 180:
		await steps(1)
		check(duty.state != GuardDuty.State.CHASE, "leaves the player alone")
		if duty.state == GuardDuty.State.CHASE:
			return
	check(await until(func() -> bool: return not duty.is_active(), 20.0), "and gives up searching")


func test_who_then_sees_a_blow_does_know() -> void:
	var guard: Person = await _found_body()
	var duty := Watcher.of(guard) as GuardDuty
	_player.global_position = guard.global_position - guard.global_basis.z * 3.0
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(duty.knows_culprit and duty.state == GuardDuty.State.CHASE, "caught")


func test_reinforcements_know_no_more_than_the_rest() -> void:
	var office_round := await _start(4)
	var backup: Reinforcements = office_round.get_node("Reinforcements")
	var finder: Person = get_tree().get_nodes_in_group("staff")[0]
	var watcher := Watcher.of(finder)
	watcher.seen_at = Vector3(5, 0, 10)
	watcher.knows_culprit = false
	PeopleEvents.alarm_raised.emit(finder)
	await steps(5)
	check(not backup._knows, "no description")
	check(backup._last_seen.distance_to(_player.global_position) > 3.0, "and not where the player is")
	backup._send()
	for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
		check(not duty.knows_culprit, "guard only searches")


func test_weapons_lie_ready() -> void:
	await _start(4)
	await steps(5)
	var kinds := get_tree().get_nodes_in_group(ThrownItem.GROUP).map(func(item: ThrownItem) -> int: return item.kind)
	check(ThrownItem.Kind.CAKE_KNIFE in kinds and ThrownItem.Kind.SCREWDRIVER in kinds, "knife and screwdriver")
	check(kinds.size() >= 6, "enough to find: %d" % kinds.size())
	for item: ThrownItem in get_tree().get_nodes_in_group(ThrownItem.GROUP):
		print("lies ", ThrownItem.Kind.keys()[item.kind], " ", item.global_position.snapped(Vector3.ONE * 0.01))


## The player keeps aiming. Nobody may hang on that endlessly; whoever
## no longer sees it may stand calmly.
func test_keeping_aim_gets_nobody_stuck() -> void:
	for round_seed: int in [1, 2, 3, 4]:
		seed(round_seed)
		for child in stage.get_children():
			child.free()
		await _setup()
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		var people: Array[Person] = []
		for i in 4:
			people.append(_person(Vector3.BACK.rotated(Vector3.UP, i * 0.5 - 0.75) * 5.0))
		await steps(3)
		var threat := Assault.new()
		stage.add_child(threat)
		threat.tool = &"thrown"
		Events.sabotage_started.emit(threat, _player)
		await steps(60)
		var still := {}
		var worst := 0
		var resets := 0
		for i in 40 * 60:
			await steps(1)
			for person in people:
				var watcher := Watcher.of(person)
				if Fighter.of(person).is_active() and watcher.suspicion > 0.0:
					resets += 1
				var is_idle := not person.is_walking and Fighter.of(person).state in [Fighter.State.CALM, Fighter.State.SHOCKED, Fighter.State.KEEP_AWAY] \
						and not watcher._is_busy() and watcher.sees_threat()
				still[person] = still.get(person, 0) + 1 if is_idle else 0
				worst = maxi(worst, still[person])
		check_equal(resets, 0, "the sign does not keep filling up again")
		check(worst < 5 * 60, "nobody stands idle for long: %.1f s" % (worst / 60.0))
		Events.sabotage_stopped.emit(threat, _player)
		check(await until(func() -> bool: return people.all(func(person: Person) -> bool:
			return not Fighter.of(person).is_active()), 45.0), "and then everyone calms down")
