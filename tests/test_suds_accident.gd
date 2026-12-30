extends TestCase
## Suds: knocking over the bucket, slipping, bowling, power, mopping up and
## refilling, and the cleaner who takes his bucket along.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const PERSON := preload("res://people/person.tscn")
const PLAYER := preload("res://player/consultant.tscn")
const BUCKET := preload("res://world/furniture/cleaning_bucket.tscn")
const SUDS := preload("res://accidents/suds/suds_bucket.tscn")
const PUDDLE := preload("res://accidents/suds/suds_puddle.tscn")
const LEVEL := preload("res://office/play_office.tscn")
const FLOOR := preload("res://office/office_floor.tscn")

var _bucket: Node3D
var _suds: SudsBucket
var _sabotage: Sabotage


class FakeHud:
	extends Node
	var heard: Array[String] = []

	func _ready() -> void:
		Events.announced.connect(announce)

	func announce(text: String) -> void:
		heard.append(text)


func _add_bucket(at: Vector3 = Vector3.ZERO) -> void:
	_bucket = BUCKET.instantiate()
	_bucket.position = at
	_suds = SUDS.instantiate()
	_suds.notice_time = 2.0
	_bucket.add_child(_suds)
	stage.add_child(_bucket)
	_sabotage = _suds.get_node("Sabotage")


func _person(at: Vector3, angle: float = 0.0) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.rotation.y = angle
	stage.add_child(person)
	return person


func _cleaner(at: Vector3) -> Person:
	var person := _person(at)
	person.profile = StaffProfile.new()
	person.profile.role = Roles.CLEANER
	person.add_to_group("staff")
	_suds._find_cleaner()
	return person


func _puddle(at: Vector3, flow_time: float = 0.0) -> SudsPuddle:
	var puddle: SudsPuddle = PUDDLE.instantiate()
	puddle.flow_time = flow_time
	puddle.position = at
	stage.add_child(puddle)
	return puddle


func _add_wall(at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	wall.add_child(shape)
	wall.position = at
	stage.add_child(wall)


func _is_down(person: Person) -> bool:
	return person.look.action == CharacterLook.Action.SLIP


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func test_puddle_runs_away_from_the_player() -> void:
	add_floor()
	for angle: float in [0.0, PI / 2.0, 2.5]:
		_add_bucket()
		var actor := _person(Vector3.ZERO, angle)
		actor.position = actor.basis.z * 0.9
		await steps(2)
		check(_sabotage.can_perform(), "the bucket can be knocked over")
		_sabotage.perform(actor)
		await steps(20)
		check(_suds.puddle.current_radius() < 1.55, "still spreading")
		await steps(60)
		var offset := _flat(_suds.puddle.center() - _bucket.global_position)
		check(offset.normalized().dot(-actor.basis.z) > 0.97, "lies ahead of the player (%s)" % offset)
		check(offset.length() > 1.0 and offset.length() < 2.2, "starts at the bucket (%.2f)" % offset.length())
		check_equal(_suds.puddle.current_radius(), 1.6, "radius")
		check(_bucket.global_basis.y.dot(-actor.basis.z) > 0.9, "the bucket lies the same way")
		check(not _sabotage.can_perform(), "empty is empty")
		check(not _is_down(actor), "the player does not stand in it")
		_suds.puddle.free()
		_bucket.free()
		actor.free()


func test_wall_holds_back_the_suds() -> void:
	add_floor()
	_add_wall(Vector3(0, 1, -1.0), Vector3(8, 2, 0.2))
	_add_bucket()
	var actor := _person(Vector3(0, 0, 0.9))
	var behind := _person(Vector3(0.2, 0, -1.6))
	var before := _person(Vector3(0.9, 0, -0.4))
	await steps(3)
	_sabotage.perform(actor)
	await steps(70)
	check(_suds.puddle.center().z > -0.9, "stays on this side")
	check(not _is_down(behind), "behind the wall it stays dry")
	check(_is_down(before), "in front of it not")
	_suds.puddle.add_trait(Traits.Type.POWERED)
	await steps(5)
	check(not behind.health.is_dead, "and safe")


func test_slipping_is_never_deadly_and_does_not_go_through_walls() -> void:
	add_floor()
	_add_wall(Vector3(0, 1, -2.6), Vector3(12, 2, 0.2))
	_puddle(Vector3.ZERO)
	await steps(3)
	var people: Array[Person] = []
	for i in 5:
		people.append(_person(Vector3(-1.0 + i * 0.5, 0, 2.6)))
		people[i].walk_to(Vector3(-1.0 + i * 0.5, 0, -2.0))
	check(await until(func() -> bool: return people.any(_is_down), 3.0), "someone goes down")
	for i in 60 * 20:
		await steps(1)
		for person in people:
			if person.global_position.z < -2.45:
				check(false, "through the wall: %s" % person.global_position)
				return
	for person in people:
		check(not person.health.is_dead, "still alive")
		check(not _is_down(person) and not person.look.is_busy(), "stands again")
		check(not person.has_node("SlipShow"), "show is over")


func test_slides_far_enough_and_then_looks_angry() -> void:
	add_floor()
	var hud := FakeHud.new()
	stage.add_child(hud)
	var puddle := _puddle(Vector3.ZERO)
	var person := _person(Vector3(2.6, 0, 0))
	person.walk_to(Vector3(-4.0, 0, 0))
	check(await until(person.is_slipping, 3.0), "slips")
	var from := person.global_position
	await until(func() -> bool: return not person.is_slipping(), 2.0)
	check(from.distance_to(person.global_position) > 2.8, "far enough to hit something")
	check(await until(func() -> bool: return not _is_down(person), 5.0), "gets up")
	await steps(45)
	check(not person.is_walking or person.velocity.length() < 0.3, "stands still for a moment")
	var offset := _flat(puddle.global_position - person.global_position).normalized()
	check((-person.global_basis.z).dot(offset) > 0.8, "looks angrily at the puddle")
	check(await until(func() -> bool: return person.global_position.x < -3.5, 8.0), "then just walks on")
	check_equal(hud.heard.size(), 1, "one notice per puddle")


func test_bowling() -> void:
	add_floor()
	_puddle(Vector3.ZERO)
	var bowler := _person(Vector3(2.6, 0, 0))
	var pin := _person(Vector3(-1.9, 0, 0.2))
	var far := _person(Vector3(-1.0, 0, 4.0))
	var desk: Workstation = load("res://world/furniture/workstation.tscn").instantiate()
	stage.add_child(desk)
	desk.position = Vector3(0, 0, 6)
	bowler.walk_to(Vector3(-5, 0, 0))
	check(await until(func() -> bool: return _is_down(pin), 4.0), "the colleague goes over")
	await steps(400)
	check(not pin.health.is_dead and not bowler.health.is_dead, "nobody gets hurt")
	check(not _is_down(pin), "and stands again")
	check(pin.global_position.x < -2.5, "he slid along")
	check(far.global_position.distance_to(Vector3(-1.0, 0, 4.0)) < 0.1, "whoever stands further on stays standing")


func test_power_is_deadly() -> void:
	add_floor()
	var puddle := _puddle(Vector3.ZERO)
	var person := _person(Vector3(0.4, 0, 0))
	person.is_seated = true
	var dry := _person(Vector3(3.0, 0, 0))
	await steps(20)
	check(not _is_down(person), "whoever sits stays seated")
	puddle.add_trait(Traits.Type.POWERED)
	await steps(6)
	check(person.health.is_dead, "hit")
	check_equal(person.health.last_cause, Spill.CAUSE, "cause")
	check(not dry.health.is_dead, "whoever stands dry is not")


func test_after_three_times_he_watches_out() -> void:
	add_floor()
	var puddle := _puddle(Vector3.ZERO)
	var person := _person(Vector3(5, 0, 0))
	await steps(3)
	var falls := [0]
	puddle.person_slipped.connect(func(_who: Person) -> void: falls[0] += 1)
	for i in 5:
		person.global_position = Vector3(5, 0, 0)
		person.velocity = Vector3.ZERO
		await steps(4)
		person.global_position = Vector3(1.0, 0, 0)
		await steps(6)
		await until(func() -> bool: return not person.look.is_busy() and not person.has_node("SlipShow"), 8.0)
	check_equal(falls[0], 3, "times slipped")


func test_dries_up() -> void:
	add_floor()
	var puddle := _puddle(Vector3.ZERO)
	check(puddle.lifetime >= 55.0, "stays about a minute")
	puddle.lifetime = 1.0
	puddle.dry_time = 1.0
	await steps(90)
	check(is_instance_valid(puddle) and puddle.current_radius() < 1.4, "gets smaller")
	await steps(60)
	check(not is_instance_valid(puddle), "is gone")


func test_player_walks_carefully() -> void:
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	await steps(2)
	var speed := player.speed
	var puddle := _puddle(Vector3.ZERO)
	await steps(5)
	check(player.speed < speed * 0.7, "trager")
	check(player.velocity.length() < 0.1, "does not slip")
	puddle.queue_free()
	await steps(3)
	check_equal(player.speed, speed, "then normal again")


func test_cleaner_mops_and_refills() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0.3, 0, 1.0))
	var actor := _person(Vector3(0, 0, 0.9))
	for round_number in 3:
		await steps(3)
		check(_sabotage.can_perform(), "round %d: bucket is full" % round_number)
		_sabotage.perform(actor)
		await steps(100)
		check_equal(cleaner.controller, null, "he does not notice at once")
		check(not _is_down(cleaner), "he knows his own suds")
		check(await until(func() -> bool: return _suds.chore == SudsBucket.Chore.MOP, 5.0), "starts mopping")
		check(await until(func() -> bool: return not is_instance_valid(_suds.puddle), 15.0), "puddle is gone")
		check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 25.0), "fills the bucket")
		check(await until(func() -> bool: return cleaner.controller == null, 5.0), "and carries on")
		check(_bucket.global_basis.y.y > 0.99, "bucket stands upright")
		actor.position = _bucket.global_position + actor.basis.z * 0.9
	check_equal(_suds.times_cleaned, 3, "times cleaned up")


func test_dead_cleaner_leaves_the_bucket() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0, 0, 1.0))
	cleaner.walk_to(Vector3(0, 0, 9.0))
	await steps(180)
	var place := _bucket.global_position
	check(place.z > 2.0, "the bucket comes along (%s)" % place)
	cleaner.health.take_damage(INF, &"test")
	await steps(60)
	check(_bucket.global_position.distance_to(place) < 0.1, "stays put")
	check(_sabotage.can_perform(), "usable")
	_sabotage.perform(_person(place + Vector3(0, 0, 0.9)))
	await steps(180)
	check(is_instance_valid(_suds.puddle), "and just gives a puddle")


func test_death_while_mopping() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0.3, 0, 1.0))
	_sabotage.perform(_person(Vector3(0, 0, 0.9)))
	check(await until(func() -> bool: return _suds._work > 0.5, 15.0), "he mops")
	cleaner.health.take_damage(INF, &"test")
	await steps(120)
	check(is_instance_valid(_suds.puddle), "the rest of the puddle remains")
	check(cleaner.look.action == CharacterLook.Action.DEAD, "he lies down")


func test_bucket_follows_on_the_floor() -> void:
	await _run_floor(11)


func test_bucket_follows_in_a_real_round() -> void:
	await _run_floor(7, true)


## Over four minutes of office. The player knocks the bucket over as soon as he stands at the loose
## window, and later once more wherever he is then.
func _run_floor(staff_seed: int, in_round: bool = false) -> void:
	var level: Node3D
	_suds = SUDS.instantiate()
	if in_round:
		# With witnesses, HUD and dossier. The staff only arrive after loading.
		level = LEVEL.instantiate()
		without_cutaway(level)
		level.get_node("Round").set("with_furniture_accidents", false)
		(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
		_bucket = level.get_node("Floor/Rooms/Toilets/Furniture/Bucket")
		stage.add_child(level)
		_bucket.add_child(_suds)
		await until(func() -> bool: return _suds.cleaner != null, 10.0)
	else:
		level = FLOOR.instantiate()
		without_cutaway(level)
		level.set_script(null)
		stage.add_child(level)
		_bucket = level.get_node("Rooms/Toilets/Furniture/Bucket")
		_bucket.add_child(_suds)
		var spawner := StaffSpawner.new()
		spawner.staff = OFFICE_STAFF
		spawner.staff_seed = staff_seed
		spawner.autostart = false
		level.add_child(spawner)
		spawner.spawn()
	_sabotage = _suds.get_node("Sabotage")
	pocket_pencil(get_tree().get_first_node_in_group("player"))
	var cleaner := _suds.cleaner
	check(cleaner != null, "cleaner found")
	# No player, otherwise witnesses go after him.
	var actor := Node3D.new()
	level.add_child(actor)
	var window := Vector3(-15.5, 0, -13.1)
	var rooms := {}
	var falls := [0]
	var tips := 0
	var refills: Array[int] = []
	var last: Dictionary[Person, Vector3] = {}
	var moved_at: Dictionary[Person, int] = {}
	for second in 270:
		await steps(60)
		var routine := Routine.of(cleaner)
		if _suds.state == SudsBucket.State.FULL and routine.activity == Routine.CLEAN \
				and routine.state == Routine.State.BUSY:
			var gap := _flat(cleaner.global_position - _bucket.global_position).length()
			check(gap < 1.6, "bucket is near him (%.1f m)" % gap)
			rooms[Room.at(get_tree(), _bucket.global_position).name] = true
			var by_window := _flat(_bucket.global_position - window).length() < 3.6
			if (tips == 0 and by_window) or (tips == 1 and second > 150):
				tips += 1
				# As if the player stands behind the bucket and looks at the window.
				var aim := _flat(window - _bucket.global_position)
				actor.rotation.y = atan2(-aim.x, -aim.z)
				check(_sabotage.perform(actor), "knocking over works")
				await steps(1)
				_suds.puddle.person_slipped.connect(func(_who: Person) -> void: falls[0] += 1)
				_sabotage.restored.connect(func() -> void: refills.append(second), CONNECT_ONE_SHOT)
				if tips == 1:
					await steps(65)
					check(_flat(_suds.puddle.center() - window).length() < 2.0, "puddle lies by the window (%s)" % _suds.puddle.center())
		for person: Person in get_tree().get_nodes_in_group("staff"):
			check(not person.health.is_dead, "%s is dead" % person.name)
			if not last.has(person) or person.global_position.distance_to(last[person]) > 0.4:
				last[person] = person.global_position
				moved_at[person] = second
			if second - moved_at[person] > 50:
				check(false, "%s stands still at %s (%s)" % [person.name, person.global_position, Routine.of(person).activity])
				moved_at[person] = second
	check(tips >= 2, "could knock over %d times" % tips)
	check(refills.size() >= 1, "bucket refilled")
	check(rooms.has("OpenOffice") and rooms.has("CopyRoom"), "bucket was in %s" % [rooms.keys()])
	print("    seed %d: slipped %d times, bucket in %s" % [staff_seed, falls[0], rooms.keys()])


func test_texts() -> void:
	for key in SudsBucket.COMPLAINTS:
		check(Texts.count(key) >= 2, "%s has variants" % key)
