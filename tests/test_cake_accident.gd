extends TestCase
## Treat moment and the upgraded cake.

const LEVEL := preload("res://office/play_office.tscn")
const ACCIDENT := preload("res://office/accidents/cake/cake_accident.tscn")
const DEMO := preload("res://office/accidents/cake/cake_demo.tscn")
const PERSON := preload("res://people/person.tscn")

var _level: Node3D
var _treat: TreatBreak
var _accident: CakeAccident
var _heard: Array[String] = []


## The real level, with cake and treat added.
func _load_level(level_seed: int, first_after: float) -> void:
	_heard.clear()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	_level.get_node("Round").set("with_furniture_accidents", false)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = level_seed
	(_level.get_node("Assignment") as Assignment).random_seed = level_seed
	_treat = TreatBreak.new()
	_treat.random_seed = level_seed
	_treat.first_after = first_after
	_level.add_child(_treat)
	stage.add_child(_level)
	# Replaces OfficeRound, for when it hangs up the cake itself later.
	var cake := _level.get_node("Floor/Rooms/Canteen/Furniture/Cake")
	_accident = cake.get_node_or_null("CakeAccident")
	if _accident == null:
		_accident = ACCIDENT.instantiate()
		cake.add_child(_accident)
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 13, 10.0)
	await until(func() -> bool: return Routine.of(_staff()[0])._has_paths(), 10.0)
	pocket_pencil(get_tree().get_first_node_in_group("player"))


## Bare room with the demo: everything stands close to the table.
func _load_demo(sabotaged: bool) -> void:
	var demo: Node3D = DEMO.instantiate()
	stage.add_child(demo)
	_treat = demo.get_node("TreatBreak")
	_accident = demo.get_node("Canteen/Furniture/Cake/CakeAccident")
	if not sabotaged:
		(_accident.get_node("Sabotage") as Sabotage).restore()


func _staff() -> Array[Person]:
	var result: Array[Person] = []
	result.assign(get_tree().get_nodes_in_group("staff"))
	return result


func _dead() -> Array[Person]:
	return _staff().filter(func(person: Person) -> bool: return person.health.is_dead)


func _reach_stage(stage_wanted: TreatBreak.Stage, seconds: float) -> bool:
	return await until(func() -> bool: return _treat.stage == stage_wanted, seconds)


func test_innocent_moment_ends_well() -> void:
	await _load_level(11, 20.0)
	check(await _reach_stage(TreatBreak.Stage.ANNOUNCED, 6.0), "announced 15 seconds ahead")
	check(_treat._clock < 6.0, "on time")
	check(_treat.attending().is_empty(), "nobody on the way yet")
	check(await _reach_stage(TreatBreak.Stage.CHEERING, 65.0), "they gather")
	var guests := _treat.attending()
	check(guests.size() >= 4 and guests.size() <= 5, "%d gasten" % guests.size())
	for person in guests:
		check(person.profile.job != StaffProfile.Job.GUARD, "the guard stays at his post")
		check(CakeClips.is_playing(person.look, CakeClips.CLAP), "%s claps" % person.name)
		var offset := _treat.center() - person.global_position
		check(absf(offset.length() - TreatBreak.RING_RADIUS) < 0.5, "in the circle, at %.2f m" % offset.length())
		for other in guests:
			check(other == person or other.global_position.distance_to(person.global_position) > 0.35, "not inside each other")
	check(_treat.eaters.is_empty(), "not eaten yet")
	check(await until(func() -> bool: return _treat.eaters.size() == guests.size(), 8.0), "everyone eats")
	check(await _reach_stage(TreatBreak.Stage.WAITING, 15.0), "it ends at some point")
	check(_dead().is_empty(), "everyone lives")
	check_equal(_accident.phase, Accident.Phase.IDLE, "cake is just cake")
	check(get_tree().get_nodes_in_group("staff").all(func(person: Person) -> bool:
		return not CakeClips.is_playing(person.look, CakeClips.EAT)), "nobody keeps chewing")
	var working := await until(func() -> bool:
		return guests.all(func(person: Person) -> bool:
			return Routine.of(person).state == Routine.State.BUSY and Routine.of(person).activity != Routine.TREAT), 90.0)
	check(working, "everyone is busy with something again")
	check(_treat._next - 20.0 >= 210.0 and _treat._next - 20.0 <= 240.0, "next time after %.0f s" % (_treat._next - 20.0))


func test_nobody_eats_outside_the_moment() -> void:
	await _load_level(12, 1000.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	for second in 90:
		await steps(60)
		check(_staff().all(func(person: Person) -> bool:
			return Routine.of(person).activity != Routine.TREAT), "someone stands at the cake")
	check(_treat.eaters.is_empty() and _dead().is_empty(), "nobody ate, nobody fell")
	check_equal(_accident.phase, Accident.Phase.ARMED, "the cake waits")


func test_after_sabotage_exactly_who_ate_falls() -> void:
	await _load_level(11, 20.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	var near := {"seen": false}
	var listener := func(accident: Accident, phase: Accident.Phase) -> void:
		if accident == _accident and phase == Accident.Phase.NEAR_MISS:
			near.seen = true
			check(_dead().is_empty(), "nobody falls at the first bite")
	Events.accident_phase_changed.connect(listener)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 110.0), "the second bite is a hit")
	Events.accident_phase_changed.disconnect(listener)
	check(near.seen, "first a burp")
	var eaters := _accident._eaters
	var domino: CakeDomino = _accident.get_node("Domino")
	check(await until(func() -> bool: return domino.is_done, 12.0), "everyone is down")
	check_equal(_dead().size(), eaters.size(), "number of victims")
	for person in eaters:
		check(person.health.is_dead and person.health.last_cause == &"cake", "%s ate and fell" % person.name)
		check(absf(person.global_position.y) < 0.1, "%s does not lie in the air" % person.name)
		for bone: String in ["Head", "Hips"]:
			check(OfficeRoom.at(get_tree(), person.look.bone_position(bone)) == OfficeRoom.at(get_tree(), _accident.global_position),
					"%s stays in the canteen" % person.name)
	check(domino.starts.size() >= 4, "one after another")
	for i in range(2, domino.starts.size()):
		check(domino.starts[i] - domino.starts[i - 1] < domino.starts[i - 1] - domino.starts[i - 2], "faster and faster")
	var last := _accident._order[-1]
	var head := last.look.bone_position("Head") - _accident.global_position
	check(Vector2(head.x, head.z).length() < 0.3 and head.y > 0.0, "the last one lies in the cake (%s)" % head)
	check_equal(_treat.stage, TreatBreak.Stage.CLOSED, "there is no next treat")
	# The rest of the office carries on.
	var alive := _staff().filter(func(person: Person) -> bool: return not person.health.is_dead)
	var from: Dictionary[Person, Vector3] = {}
	var moved: Dictionary[Person, bool] = {}
	for person: Person in alive:
		from[person] = person.global_position
	for second in 90:
		if moved.size() == alive.size():
			break
		await steps(60)
		for person: Person in alive:
			if person.global_position.distance_to(from[person]) > 0.5:
				moved[person] = true
	check_equal(moved.size(), alive.size(), "everyone alive still walks around")


## With the normal timings of the game.
func test_by_itself_within_five_minutes() -> void:
	await _load_level(13, 120.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 300.0), "happens by itself")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 12.0), "everyone is down")
	check(_dead().size() >= 3, "%d slachtoffers" % _dead().size())


func test_who_walks_away_later_still_fell_because_he_ate() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _treat.eaters.size() == 5, 25.0), "five eaters")
	await steps(150)
	var runner := _treat.eaters[0]
	runner.take_control(self, 20)
	runner.walk_to(runner.global_position + Vector3(-1.5, 0, 1.5))
	var late := PERSON.instantiate() as Person
	stage.add_child(late)
	late.global_position = _accident.cake.global_position * Vector3(1, 0, 1) + Vector3(-2.6, 0, 1.0)
	check(await until(func() -> bool: return runner.health.is_dead, 20.0), "walking away no longer helps")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 10.0), "everyone is down")
	check(not late.health.is_dead, "who stood by without eating lives")
	check(late.controller == null, "and is free again after the scare")


func test_restoring_makes_the_cake_normal_again() -> void:
	_load_demo(true)
	check(await _reach_stage(TreatBreak.Stage.EATING, 25.0), "they eat")
	await steps(100)
	(_accident.get_node("Sabotage") as Sabotage).restore()
	check(await _reach_stage(TreatBreak.Stage.WAITING, 15.0), "moment ends")
	await steps(120)
	check(_dead().is_empty(), "everyone lives")
	check(not _accident._light.visible, "the candles burn normally again")


func test_dead_and_vanished_guests_hold_nothing_up() -> void:
	for sabotaged: bool in [false, true]:
		_load_demo(sabotaged)
		check(await _reach_stage(TreatBreak.Stage.GATHERING, 5.0), "they set off")
		await steps(20)
		var guests := _staff()
		guests[0].health.take_damage(INF, &"test")
		guests[1].queue_free()
		check(await _reach_stage(TreatBreak.Stage.EATING, 60.0), "the rest just starts")
		check(await until(func() -> bool: return _treat.eaters.size() == 3, 5.0), "three eaters")
		var survivor := _treat.eaters[0]
		var killed := _treat.eaters[1]
		_treat.eaters[2].queue_free()
		await steps(2)
		killed.health.take_damage(INF, &"test")
		if sabotaged:
			check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 25.0), "the last one falls")
			check_equal(survivor.health.last_cause, &"cake", "by the cake")
			check_equal(killed.health.last_cause, &"test", "who was already dead, not again")
		else:
			check(await _reach_stage(TreatBreak.Stage.WAITING, 20.0), "moment ends")
			check(not survivor.health.is_dead, "the last guest lives")
		for child in stage.get_children():
			child.free()
		await steps(2)


## If the one it started with drops out, the cake simply waits for the next bite.
func test_first_eater_drops_out() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _treat.eaters.size() == 5, 25.0), "five eaters")
	await steps(10)
	_treat.eaters[0].free()
	await steps(120)
	check_equal(_accident.phase, Accident.Phase.ARMED, "armed again")
	check(await _reach_stage(TreatBreak.Stage.WAITING, 20.0), "moment ends")
	check(_dead().is_empty(), "the rest lives until the next treat")


func test_guest_disappears_during_the_domino() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 40.0), "hit")
	var order := _accident._order.duplicate()
	order[1].free()
	order[-1].free()
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 15.0), "carries on")
	check_equal(_dead().size(), 3, "the others fall")


## On average at least once in two times, so never absent twice in a row.
func test_target_comes_often_enough() -> void:
	await _load_level(11, 1000.0)
	var target := _treat._target()
	check(target != null, "there is a target")
	var missed := 0
	var came := 0
	for i in 40:
		var guests := _treat._choose_guests()
		check(guests.size() >= 4 and guests.size() <= 5, "number of guests")
		if guests.has(target):
			came += 1
			missed = 0
		else:
			missed += 1
		check(missed < 2, "missed twice in a row")
	check(came >= 20 and came < 40, "%d of the 40 times" % came)


func test_player_can_reach_it() -> void:
	await _load_level(11, 1000.0)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var sabotage: Sabotage = _accident.get_node("Sabotage")
	for spot in Spot.of_kind(get_tree(), Spot.Kind.CAKE):
		player.global_position = spot.global_position + Vector3(0, 0, -0.35)
		await steps(20)
		var distance := Reach.flat_distance(player.global_position, sabotage.global_position)
		check(player.pencil._can_reach(sabotage), "player stands at %.2f m" % distance)


func test_teksten() -> void:
	for text in Texts.all("TREAT_INVITATION"):
		check(text.contains("{from}") and text.contains("{until}"), "time is missing: " + text)
	check_equal(TreatBreak._time_text(14 * 60 + 2), "14:02", "klok")


func test_demo_runs() -> void:
	_load_demo(true)
	check(await _reach_stage(TreatBreak.Stage.CLOSED, 50.0), "demo ends")
	check_equal(_dead().size(), 5, "with everyone on the ground")
