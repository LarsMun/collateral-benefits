extends TestCase
## Loose window: leaning, falling, and the gap that remains.

const PERSON := preload("res://people/person.tscn")
const SHELL := preload("res://office/look/open_office_shell.tscn")
const ACCIDENT := preload("res://office/accidents/window/window_accident.tscn")
const LEVEL := preload("res://office/play_office.tscn")
const SPILL := preload("res://core/spill.tscn")
const PLACE := Vector3(-6.5, 0, -3.1)

var _shell: Node3D
var _accident: WindowAccident
var _sabotage: Sabotage
var _spot: Spot


func _setup(near_misses: int = 1) -> void:
	_shell = SHELL.instantiate()
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_shell.get_node("LooseWindow").add_child(_accident)
	stage.add_child(_shell)
	_sabotage = _accident.get_node("Sabotage")
	_spot = Spot.new()
	_spot.kind = Spot.Kind.WINDOW
	_spot.position = PLACE
	stage.add_child(_spot)
	await steps(2)


func _person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func _visitor() -> Person:
	var person := _person(PLACE)
	_spot.claim(person)
	return person


## Makes someone slip in the direction of the window.
func _slide(from: Vector3) -> Person:
	var person := _person(from)
	person.velocity = Vector3(0, 0, -1.6)
	person.slip()
	return person


func _dead(person: Person) -> Callable:
	return func() -> bool: return person.health.is_dead


func _gone(person: Person) -> Callable:
	return func() -> bool: return person.global_position.y < -50.0


func _is_leaning(person: Person) -> bool:
	return person.look.bone_position("Hips").z < PLACE.z - 0.6


func _load_level() -> void:
	_shell = null
	var level: Node3D = LEVEL.instantiate()
	without_cutaway(level)
	level.get_node("Round").set("with_furniture_accidents", false)
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	var window := level.get_node("Floor/Rooms/OpenOffice/OpenOffice/Shell/LooseWindow")
	_accident = ACCIDENT.instantiate()
	window.add_child(_accident)
	_sabotage = _accident.get_node("Sabotage")
	_spot = level.get_node("Floor/Rooms/OpenOffice/Window1")
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 13, 10.0)
	pocket_pencil(get_tree().get_first_node_in_group("player"))
	await steps(30)


func test_without_sabotage_nobody_leans() -> void:
	await _setup(0)
	var person := _visitor()
	await steps(400)
	check(not person.health.is_dead, "still alive")
	check(not _is_leaning(person), "stays upright")
	check_equal(_accident.phase, Accident.Phase.IDLE, "ongeval slaapt")


func test_first_close_call_then_out_with_the_window() -> void:
	await _setup()
	var note: Node3D = _shell.get_node("LooseWindow/Note")
	var frame: Node3D = _shell.get_node("LooseWindow/FrameTop")
	var straight := frame.global_transform
	check(_sabotage.perform(null), "frame loose")
	var person := _visitor()
	var colleague := _person(PLACE + Vector3(0.4, 0, 1.6))
	check(await until(func() -> bool: return _is_leaning(person), 5.0), "starts leaning")
	check(await until(func() -> bool: return _accident._near_misses_left == 0, 5.0), "close call")
	await steps(20)
	check(not person.health.is_dead, "the first time it just goes well")
	check(frame.global_position.distance_to(straight.origin) > 0.15, "window hangs crooked")
	await steps(35)
	check(not _is_leaning(person), "springt overeind")
	await steps(105)
	check(frame.global_position.distance_to(straight.origin) < 0.02, "netjes teruggezet")
	check(await until(_dead(person), 6.0), "the second time is a hit")
	check_equal(person.health.last_cause, &"window", "oorzaak")
	await steps(2 * 60)
	check(person.look.global_position.z < -4.6, "hangs outside")
	check(person.global_position.distance_to(PLACE) < 0.3, "the person himself is still at the window, for camera and witnesses")
	check(await until(_gone(person), 5.0), "falls out of view")
	check(not person.visible and is_instance_valid(person), "invisible but not removed")
	check(note.global_position.y < 0.05, "note lies on the floor")
	check(not frame.visible, "window is gone")
	check(not colleague.health.is_dead, "colleague beside him still alive")
	check(not _spot.is_in_group("spots"), "the spot at the window lapses")
	await steps(200)
	check((_accident.get_node("Draft") as WindowDraft).flying() > 0, "papers are blowing")


func test_no_sabotage_while_someone_stands_there() -> void:
	await _setup()
	var player: Consultant = preload("res://people/consultant.tscn").instantiate()
	player.position = PLACE + Vector3(1.0, 0, 2.0)
	stage.add_child(player)
	await steps(2)
	check(not _sabotage.can_be_done_by(player), "without a screwdriver it fails")
	check(_sabotage.blocked_reason(player).contains(Texts.one("METHOD_SCREWDRIVER")), "and the prompt says so")
	player.fight.take_weapon(ThrownItem.make(stage, ThrownItem.Kind.SCISSORS, Vector3.UP))
	check(not _sabotage.can_be_done_by(player), "not with scissors either")
	player.fight.take_weapon(ThrownItem.make(stage, ThrownItem.Kind.SCREWDRIVER, Vector3.UP))
	check(_sabotage.can_be_done_by(player), "with a screwdriver it works")
	player.fight.toggle_hidden()
	check(_sabotage.can_be_done_by(player), "also from his coat")
	var person := _visitor()
	check_equal(_sabotage.blocked_reason(player), Texts.one("BLOCKED_AT_WINDOW"), "someone stands in front")
	person.global_position += Vector3(0, 0, 3)
	check(_sabotage.can_be_done_by(player), "now it works")
	check(_sabotage.perform(player), "frame loose")
	check(player.fight.weapon != null, "the screwdriver stays intact")


func test_who_is_called_away_survives() -> void:
	await _setup(0)
	_sabotage.perform(null)
	var person := _visitor()
	check(await until(func() -> bool: return _is_leaning(person), 5.0), "starts leaning")
	person.take_control(self, 20)
	await steps(200)
	check(not person.health.is_dead, "still alive")
	check(not _is_leaning(person), "stands upright again")
	check_equal(_accident.phase, Accident.Phase.ARMED, "waits for the next one")


func test_restoring_makes_the_window_safe_again() -> void:
	await _setup(0)
	var note: Node3D = _shell.get_node("LooseWindow/Note")
	var frame: Node3D = _shell.get_node("LooseWindow/FrameTop")
	var straight := frame.transform
	var paper := note.transform
	_sabotage.perform(null)
	var person := _visitor()
	check(await until(func() -> bool: return note.transform != paper, 6.0), "note comes loose")
	_sabotage.restore()
	check(person.controller != _accident, "control is back")
	await steps(240)
	check(not person.health.is_dead, "still alive")
	check_equal(_accident.phase, Accident.Phase.IDLE, "onschadelijk")
	check(frame.transform.is_equal_approx(straight), "window is straight")
	check(note.transform.is_equal_approx(paper), "note hangs again")
	person.global_position += Vector3(0, 0, 3)
	check(_sabotage.can_perform(), "can be done again")


func test_slipping_at_the_window() -> void:
	await _setup()
	var lucky := _slide(PLACE + Vector3(0, 0, 0.8))
	await steps(80)
	check(not lucky.health.is_dead, "an intact window stops him")
	lucky.free()
	_sabotage.perform(null)
	var leaner := _visitor()
	check(await until(func() -> bool: return _is_leaning(leaner), 5.0), "someone is leaning")
	var first := _slide(PLACE + Vector3(0.5, 0, 1.4))
	check(await until(_dead(first), 1.5), "slider goes straight through")
	check(not leaner.health.is_dead, "whoever just stood there does not")
	check(await until(_gone(first), 5.0), "and is gone")
	leaner.free()
	# Then it is a gap, for as many sliders as come.
	for i in 2:
		var next := _slide(PLACE + Vector3(0.2, 0, 1.4))
		check(await until(_dead(next), 1.5), "also through the gap (%d)" % i)
		check_equal(next.health.last_cause, &"window", "oorzaak")
		check(await until(_gone(next), 5.0), "gone (%d)" % i)
	var far := _slide(PLACE + Vector3(4.0, 0, 1.4))
	await steps(80)
	check(not far.health.is_dead, "slipping further on is harmless")


func test_nobody_walks_through_the_gap() -> void:
	await _load_level()
	_accident.near_misses = 0
	_accident.arm()
	var victim: Person = get_tree().get_nodes_in_group("staff")[0]
	_accident.strike_now(victim)
	check(victim.health.is_dead, "window is out")
	await steps(300)
	var region: NavigationRegion3D = _accident.get_tree().get_first_node_in_group("rooms").get_node("../../Navigation")
	region.props.add_child(Node3D.new())
	region.props.get_child(-1).free() # makes the walk routes recompute
	await steps(120)
	var outside := _spot.global_position + Vector3(0, 0, -3)
	var path := NavigationServer3D.map_get_path(region.get_navigation_map(), _spot.global_position + Vector3(0, 0, 1), outside, true)
	check(path.is_empty() or path[-1].z > _spot.global_position.z - 0.8, "no route outside")
	var person := _person(_spot.global_position)
	person.walk_to(outside)
	var player: Consultant = get_tree().get_first_node_in_group("player")
	player.global_position = _spot.global_position + Vector3(0.7, 0, 0)
	for i in 120:
		player.velocity = Vector3(0, 0, -5)
		player.move_and_slide()
		person.velocity = Vector3(0, 0, -5)
		person.move_and_slide()
		await get_tree().physics_frame
	for body: Node3D in [person, player]:
		check(body.global_position.z > _spot.global_position.z - 0.9 and absf(body.global_position.y) < 0.3, "%s stays inside" % body.name)
		check(not Health.of(body).is_dead, "%s lives" % body.name)


func test_reachable_for_the_player() -> void:
	await _load_level()
	var player: Consultant = get_tree().get_first_node_in_group("player")
	for x: float in [-0.5, 0.0, 0.6]:
		player.global_position = _spot.global_position + Vector3(x, 0, 0.1)
		await steps(3)
		check(player.pencil._can_reach(_sabotage) or _sabotage._is_watched(), "bereikbaar vanaf x = %s" % x)


## With real staff: it happens by itself and everyone just carries on afterwards.
func test_in_the_real_level() -> void:
	await _load_level()
	for person: Person in get_tree().get_nodes_in_group("staff"):
		Watcher.attach_to(person)
	var victims: Array[Person] = []
	var listener := func(person: Person, _cause: StringName) -> void: victims.append(person)
	Events.person_died.connect(listener)
	check(await until(_sabotage.can_perform, 60.0), "can be sabotaged")
	_sabotage.perform(null)
	check(await until(func() -> bool: return not victims.is_empty(), 300.0), "hit within 5 minutes")
	Events.person_died.disconnect(listener)
	if victims.is_empty():
		return
	check_equal(victims[0].health.last_cause, &"window", "through the window")
	check(await until(_gone(victims[0]), 8.0), "body is out of view")
	# A minute later: everyone lives, nobody comes to the gap and nobody is stuck.
	var visited: Dictionary[Person, Dictionary] = {}
	var second := [0]
	while second[0] < 70:
		await steps(60)
		second[0] += 1
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.health.is_dead:
				continue
			visited.get_or_add(person, {})[Routine.of(person).activity] = true
			check(Routine.of(person)._stop == null or Routine.of(person)._stop.spot != _spot, "nobody goes to the gap anymore")
	check_equal(visited.size(), 12, "the rest still lives")
	for person in visited:
		check(visited[person].size() > 1, "%s still does different things" % person.name)


func test_no_body_to_be_startled_by() -> void:
	await _setup(0)
	_sabotage.perform(null)
	var person := _visitor()
	check(await until(_dead(person), 10.0), "hit")
	check(await until(_gone(person), 6.0), "gone")
	var colleague := _person(PLACE + Vector3(0, 0, 2))
	var watcher := Watcher.attach_to(colleague)
	await steps(90)
	check(not watcher.nervous, "whoever comes later sees nothing")
