extends TestCase
## The calm day of staff with an NpcCard (task 029): they work at their desk until
## a need calls them away, at least DayPlan.min_desk_seconds and at most
## max_desk_seconds in a row. Without a card everything stays as it was.

const LEVEL := preload("res://levels/test_level/test_level.tscn")
const OFFICE_STAFF := preload("res://office/office_staff.tres")
const ADDICT := preload("res://levels/test_level/coffee_addict.tres")
const CALM := preload("res://levels/test_level/calm_type.tres")

const SEEDS: Array[int] = [7, 11, 23]
const MINUTES := 10.0
const UNSEEN_SECONDS := 5.0
## Sitting down and getting up take a moment around the desk limits.
const SLACK := 4.0

var _level: Node3D
var _player: Consultant


func _start(staff_seed: int) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	var spawner := _level.get_node("Staff") as StaffSpawner
	spawner.staff_seed = staff_seed
	(_level.get_node("Assignment") as Assignment).random_seed = 3
	stage.add_child(_level)
	var round: OfficeRound = _level.get_node("Round")
	await until(func() -> bool: return not round.assignment.targets.is_empty(), 10.0)
	await steps(10)
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)


func _employees() -> Array[Person]:
	var result: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.role == Roles.EMPLOYEE:
			result.append(person)
	return result


func test_coffee_numbers_as_designed() -> void:
	var coffee: Need = null
	for need in Need.all():
		if need.field == NpcCard.COFFEE:
			coffee = need
	check(coffee != null, "coffee is a need")
	if coffee == null:
		return
	check(is_inf(coffee.interval(0)), "0: never")
	check_equal(coffee.interval(2), 600.0, "2: about every 10 minutes")
	check_equal(coffee.interval(5), 300.0, "5: every 5 minutes")
	check_equal(coffee.interval(8), 120.0, "8: every 2 minutes")
	check_equal(coffee.interval(10), 0.0, "10: as soon as he may")
	for need in Need.all():
		check(Errand.named(need.errand) != null, "%s leads to an errand" % need.field)
		check_equal(need.seconds_between.size(), 11, "%s has a value for 0 to 10" % need.field)
		check(is_inf(need.interval(0)), "%s 0 is never" % need.field)


func test_whims_and_tempo() -> void:
	var plan := load(DayPlan.DEFAULT_PATH) as DayPlan
	check_equal(plan.min_desk_seconds, 45.0, "at least 45 seconds at the desk")
	check_equal(plan.max_desk_seconds, 120.0, "at most 2 minutes at the desk")
	check_equal(plan.spread(0), 0.0, "whims 0: fixed times")
	check(plan.spread(10) >= 0.5, "whims 10: strongly varying")
	check(plan.spread(3) < plan.spread(7), "more whims, more variation")
	check_equal(plan.tempo_factor(5), 1.0, "tempo 5 is normal")
	check(plan.tempo_factor(0) > 1.0, "tempo 0 takes longer")
	check(plan.tempo_factor(10) < 1.0, "tempo 10 is quicker")


func test_without_a_card_as_before() -> void:
	for group in OFFICE_STAFF.groups:
		check(group.cards.is_empty(), "no personal cards in the office")
		check(group.role.card == null, "no role card in the office: %s" % group.role.resource_path)
	await _start(7)
	var by_card := 0
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var routine := Routine.of(person)
		if person.profile.role == Roles.EMPLOYEE:
			check(routine.is_by_card(), "%s follows his card" % person.display_name)
			by_card += 1
		else:
			check(not routine.is_by_card(), "%s keeps his old round" % person.display_name)
	check_equal(by_card, 2, "two employees with a card")


func test_card_numbers_per_person() -> void:
	await _start(7)
	var first: Dictionary[StaffProfile, int] = {}
	var seeds: Array[int] = []
	for person in _employees():
		seeds.append(person.profile.card_seed)
	check(seeds.size() == 2 and seeds[0] != seeds[1], "each person his own card seed: %s" % [seeds])
	var cards: Array[NpcCard] = []
	for person in _employees():
		cards.append(person.profile.card)
	check(ADDICT in cards and CALM in cards, "a coffee addict and a calm type")
	var spawner := _level.get_node("Staff") as StaffSpawner
	var before: Array[int] = []
	for profile in spawner.profiles:
		before.append(profile.card_seed)
	var again: Array[int] = []
	for profile in spawner.spawn():
		again.append(profile.card_seed)
	check_equal(again, before, "the same round seed gives the same card seeds")
	# Two people with the same random range: different numbers for most seeds.
	var range := NpcCard.new()
	range.coffee = CardValue.between(0, 10)
	var differ := 0
	for round_seed in 20:
		var a := NpcCard.resolve(NpcCard.COFFEE, hash([round_seed, "card", 0]), null, range)
		var b := NpcCard.resolve(NpcCard.COFFEE, hash([round_seed, "card", 1]), null, range)
		differ += 1 if a != b else 0
	check(differ >= 14, "two people with the same range differ: %d of 20" % differ)


## After max_desk_seconds he first takes a need that is due within min_desk_seconds;
## only without one does he roam to a free spot.
func test_leaving_the_desk_prefers_a_need_that_is_almost_due() -> void:
	var plan := load(DayPlan.DEFAULT_PATH) as DayPlan
	check_equal(await _leave_with_coffee_due_in(plan, plan.min_desk_seconds - 10.0), &"coffee",
			"coffee due within %.0f s: he fetches coffee" % plan.min_desk_seconds)
	var roamed := await _leave_with_coffee_due_in(plan, plan.min_desk_seconds + 10.0)
	check(roamed in plan.roam_errands, "no need due soon: he roams to a free spot, not %s" % roamed)


## Lets the coffee addict sit out his maximum with coffee due in `seconds` and every
## other need far away; returns where he goes.
func _leave_with_coffee_due_in(plan: DayPlan, seconds: float) -> StringName:
	await _start(7)
	var addict: Person = null
	for person in _employees():
		if person.profile.card == ADDICT:
			addict = person
	var routine := Routine.of(addict)
	await until(func() -> bool: return routine.activity == Routine.WORK \
			and routine.state == Routine.State.BUSY and not addict.is_changing_seat(), 20.0)
	check(routine.rates.has(&"coffee"), "the addict needs coffee")
	for id in routine.needs:
		routine.needs[id] = 1.0 - routine.rates[id] * (seconds if id == &"coffee" else 1000.0)
	routine._desk_time = plan.max_desk_seconds
	routine._desk_check = 0.0
	await until(func() -> bool: return routine.activity != Routine.WORK, 3.0)
	return routine.activity


## Ten minutes per seed at normal speed, with the player waiting at the coffee machine.
func test_ten_calm_minutes() -> void:
	var plan := load(DayPlan.DEFAULT_PATH) as DayPlan
	var coffee_trips: Dictionary[NpcCard, int] = {ADDICT: 0, CALM: 0}
	var report: Array[String] = []
	var chances := 0
	for staff_seed in SEEDS:
		await _start(staff_seed)
		var machine := CoffeePlan.all_machines(get_tree())[0]
		var fill: Node3D = machine.get_node("DescaleSabotage")
		_player.global_position = fill.global_position + machine.global_basis * Vector3(-0.2, 0, 0.7)
		var people := _employees()
		var at_desk: Dictionary[Person, float] = {}
		# Time spent at one activity, standing or sitting, since he started on it.
		var stay: Dictionary[Person, float] = {}
		var longest: Dictionary[Person, float] = {}
		var shortest_desk: Dictionary[Person, float] = {}
		var had_outing: Dictionary[Person, bool] = {}
		var trips: Dictionary[Person, int] = {}
		for person in people:
			at_desk[person] = 0.0
			stay[person] = 0.0
			longest[person] = 0.0
			shortest_desk[person] = INF
			had_outing[person] = false
			trips[person] = 0
			var routine := Routine.of(person)
			var previous := [routine.activity]
			routine.activity_changed.connect(func(activity: StringName) -> void:
				if activity == &"coffee":
					trips[person] += 1
				if previous[0] == Routine.WORK and activity != Routine.WORK:
					# The first stay began before the round; it does not count.
					if had_outing[person]:
						shortest_desk[person] = minf(shortest_desk[person], stay[person])
					had_outing[person] = true
				previous[0] = activity
				stay[person] = 0.0)
		var tick := 1.0 / Engine.physics_ticks_per_second
		var unseen := 0.0
		var found := 0
		for frame in int(MINUTES * 60.0 * Engine.physics_ticks_per_second):
			await get_tree().physics_frame
			for person in people:
				var routine := Routine.of(person)
				if routine.state in [Routine.State.BUSY, Routine.State.CHATTING]:
					stay[person] += tick
					if routine.activity == Routine.WORK:
						at_desk[person] += tick
				longest[person] = maxf(longest[person], stay[person])
			if _is_watched():
				found += _chances_in(unseen)
				unseen = 0.0
			else:
				unseen += tick
		found += _chances_in(unseen)
		chances += found
		for person in people:
			var card := person.profile.card
			coffee_trips[card] += trips[person]
			var share := at_desk[person] / (MINUTES * 60.0)
			report.append("seed %d %s: desk %d%%, longest %.0f s, shortest desk %.0f s, coffee %d" % [
					staff_seed, "addict" if card == ADDICT else "calm", roundi(share * 100.0),
					longest[person], shortest_desk[person], trips[person]])
			check(share >= 0.6, "at his desk most of the time: %s" % report[-1])
			check(longest[person] <= plan.max_desk_seconds + SLACK, "never long in one place: %s" % report[-1])
			check(shortest_desk[person] >= plan.min_desk_seconds - SLACK,
					"long enough at his desk between outings: %s" % report[-1])
		report.append("seed %d: unseen coffee machine %d times" % [staff_seed, found])
	print("Calm day: ", "; ".join(report))
	check(coffee_trips[ADDICT] > coffee_trips[CALM], "the addict fetches more coffee: %s" % [coffee_trips.values()])
	check(chances >= MINUTES * SEEDS.size(), "the coffee machine is unseen once a minute: %d" % chances)


## Does any witness see the player as he would see him sabotage?
func _is_watched() -> bool:
	return get_tree().get_nodes_in_group("watchers").any(func(watcher: Watcher) -> bool:
		return watcher._sees_sabotage(_player))


func _chances_in(unseen: float) -> int:
	return 0 if unseen < UNSEEN_SECONDS else ceili(unseen / 60.0)
