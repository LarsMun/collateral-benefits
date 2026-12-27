extends TestCase
## Zeepsop: emmer omstoten, uitglijden, kegelen, stroom, opdweilen en opnieuw
## vullen, en de schoonmaker die zijn emmer meeneemt.

const PERSON := preload("res://people/person.tscn")
const PLAYER := preload("res://people/consultant.tscn")
const BUCKET := preload("res://office/furniture/cleaning_bucket.tscn")
const SUDS := preload("res://office/accidents/suds/suds_bucket.tscn")
const PUDDLE := preload("res://office/accidents/suds/suds_puddle.tscn")
const LEVEL := preload("res://office/play_office.tscn")
const FLOOR := preload("res://office/office_floor.tscn")

var _bucket: Node3D
var _suds: SudsBucket
var _sabotage: Sabotage


class FakeHud:
	extends Node
	var heard: Array[String] = []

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
	person.profile.job = StaffProfile.Job.CLEANER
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


func test_plas_loopt_van_de_speler_weg() -> void:
	add_floor()
	for angle: float in [0.0, PI / 2.0, 2.5]:
		_add_bucket()
		var actor := _person(Vector3.ZERO, angle)
		actor.position = actor.basis.z * 0.9
		await steps(2)
		check(_sabotage.can_perform(), "de emmer is om te stoten")
		_sabotage.perform(actor)
		await steps(20)
		check(_suds.puddle.current_radius() < 1.55, "loopt nog uit")
		await steps(60)
		var offset := _flat(_suds.puddle.center() - _bucket.global_position)
		check(offset.normalized().dot(-actor.basis.z) > 0.97, "ligt voor de speler uit (%s)" % offset)
		check(offset.length() > 1.0 and offset.length() < 2.2, "begint bij de emmer (%.2f)" % offset.length())
		check_equal(_suds.puddle.current_radius(), 1.6, "straal")
		check(_bucket.global_basis.y.dot(-actor.basis.z) > 0.9, "de emmer ligt dezelfde kant op")
		check(not _sabotage.can_perform(), "leeg is leeg")
		check(not _is_down(actor), "de speler staat er niet in")
		_suds.puddle.free()
		_bucket.free()
		actor.free()


func test_muur_houdt_het_sop_tegen() -> void:
	add_floor()
	_add_wall(Vector3(0, 1, -1.0), Vector3(8, 2, 0.2))
	_add_bucket()
	var actor := _person(Vector3(0, 0, 0.9))
	var behind := _person(Vector3(0.2, 0, -1.6))
	var before := _person(Vector3(0.9, 0, -0.4))
	await steps(3)
	_sabotage.perform(actor)
	await steps(70)
	check(_suds.puddle.center().z > -0.9, "blijft aan deze kant")
	check(not _is_down(behind), "achter de muur blijft het droog")
	check(_is_down(before), "ervoor niet")
	_suds.puddle.add_trait(Traits.Type.POWERED)
	await steps(5)
	check(not behind.health.is_dead, "en veilig")


func test_uitglijden_is_nooit_dodelijk_en_gaat_niet_door_muren() -> void:
	add_floor()
	_add_wall(Vector3(0, 1, -2.6), Vector3(12, 2, 0.2))
	_puddle(Vector3.ZERO)
	await steps(3)
	var people: Array[Person] = []
	for i in 5:
		people.append(_person(Vector3(-1.0 + i * 0.5, 0, 2.6)))
		people[i].walk_to(Vector3(-1.0 + i * 0.5, 0, -2.0))
	check(await until(func() -> bool: return people.any(_is_down), 3.0), "iemand gaat onderuit")
	for i in 60 * 20:
		await steps(1)
		for person in people:
			if person.global_position.z < -2.45:
				check(false, "door de muur: %s" % person.global_position)
				return
	for person in people:
		check(not person.health.is_dead, "leeft nog")
		check(not _is_down(person) and not person.look.is_busy(), "staat weer")
		check(not person.has_node("SlipShow"), "vertoon is klaar")


func test_glijdt_ver_genoeg_en_kijkt_daarna_kwaad() -> void:
	add_floor()
	var hud := FakeHud.new()
	hud.add_to_group("office_hud")
	stage.add_child(hud)
	var puddle := _puddle(Vector3.ZERO)
	var person := _person(Vector3(2.6, 0, 0))
	person.walk_to(Vector3(-4.0, 0, 0))
	check(await until(person.is_slipping, 3.0), "glijdt uit")
	var from := person.global_position
	await until(func() -> bool: return not person.is_slipping(), 2.0)
	check(from.distance_to(person.global_position) > 2.8, "ver genoeg om iets te raken")
	check(await until(func() -> bool: return not _is_down(person), 5.0), "staat op")
	await steps(45)
	check(not person.is_walking or person.velocity.length() < 0.3, "blijft even staan")
	var offset := _flat(puddle.global_position - person.global_position).normalized()
	check((-person.global_basis.z).dot(offset) > 0.8, "kijkt kwaad naar de plas")
	check(await until(func() -> bool: return person.global_position.x < -3.5, 8.0), "loopt daarna gewoon door")
	check_equal(hud.heard.size(), 1, "één melding per plas")


func test_kegelen() -> void:
	add_floor()
	_puddle(Vector3.ZERO)
	var bowler := _person(Vector3(2.6, 0, 0))
	var pin := _person(Vector3(-1.9, 0, 0.2))
	var far := _person(Vector3(-1.0, 0, 4.0))
	var desk: Workstation = load("res://office/furniture/workstation.tscn").instantiate()
	stage.add_child(desk)
	desk.position = Vector3(0, 0, 6)
	bowler.walk_to(Vector3(-5, 0, 0))
	check(await until(func() -> bool: return _is_down(pin), 4.0), "de collega gaat om")
	await steps(400)
	check(not pin.health.is_dead and not bowler.health.is_dead, "niemand raakt gewond")
	check(not _is_down(pin), "en staat weer")
	check(pin.global_position.x < -2.5, "hij gleed mee")
	check(far.global_position.distance_to(Vector3(-1.0, 0, 4.0)) < 0.1, "wie verderop staat, blijft staan")


func test_stroom_is_wel_dodelijk() -> void:
	add_floor()
	var puddle := _puddle(Vector3.ZERO)
	var person := _person(Vector3(0.4, 0, 0))
	person.is_seated = true
	var dry := _person(Vector3(3.0, 0, 0))
	await steps(20)
	check(not _is_down(person), "wie zit, blijft zitten")
	puddle.add_trait(Traits.Type.POWERED)
	await steps(6)
	check(person.health.is_dead, "geraakt")
	check_equal(person.health.last_cause, Spill.CAUSE, "oorzaak")
	check(not dry.health.is_dead, "wie droog staat niet")


func test_na_drie_keer_kijkt_hij_uit() -> void:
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
	check_equal(falls[0], 3, "keer uitgegleden")


func test_droogt_op() -> void:
	add_floor()
	var puddle := _puddle(Vector3.ZERO)
	check(puddle.lifetime >= 55.0, "blijft ongeveer een minuut liggen")
	puddle.lifetime = 1.0
	puddle.dry_time = 1.0
	await steps(90)
	check(is_instance_valid(puddle) and puddle.current_radius() < 1.4, "wordt kleiner")
	await steps(60)
	check(not is_instance_valid(puddle), "is weg")


func test_speler_loopt_voorzichtig() -> void:
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	await steps(2)
	var speed := player.speed
	var puddle := _puddle(Vector3.ZERO)
	await steps(5)
	check(player.speed < speed * 0.7, "trager")
	check(player.velocity.length() < 0.1, "glijdt niet uit")
	puddle.queue_free()
	await steps(3)
	check_equal(player.speed, speed, "daarna weer gewoon")


func test_schoonmaker_dweilt_en_vult_opnieuw() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0.3, 0, 1.0))
	var actor := _person(Vector3(0, 0, 0.9))
	for round_number in 3:
		await steps(3)
		check(_sabotage.can_perform(), "ronde %d: emmer is vol" % round_number)
		_sabotage.perform(actor)
		await steps(100)
		check_equal(cleaner.controller, null, "hij merkt het niet meteen")
		check(not _is_down(cleaner), "zijn eigen sop kent hij")
		check(await until(func() -> bool: return _suds.chore == SudsBucket.Chore.MOP, 5.0), "gaat dweilen")
		check(await until(func() -> bool: return not is_instance_valid(_suds.puddle), 15.0), "plas is weg")
		check(await until(func() -> bool: return _suds.state == SudsBucket.State.FULL, 25.0), "vult de emmer")
		check(await until(func() -> bool: return cleaner.controller == null, 5.0), "en gaat verder")
		check(_bucket.global_basis.y.y > 0.99, "emmer staat rechtop")
		actor.position = _bucket.global_position + actor.basis.z * 0.9
	check_equal(_suds.times_cleaned, 3, "keer opgeruimd")


func test_dode_schoonmaker_laat_de_emmer_staan() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0, 0, 1.0))
	cleaner.walk_to(Vector3(0, 0, 9.0))
	await steps(180)
	var place := _bucket.global_position
	check(place.z > 2.0, "de emmer gaat mee (%s)" % place)
	cleaner.health.take_damage(INF, &"test")
	await steps(60)
	check(_bucket.global_position.distance_to(place) < 0.1, "blijft staan")
	check(_sabotage.can_perform(), "bruikbaar")
	_sabotage.perform(_person(place + Vector3(0, 0, 0.9)))
	await steps(180)
	check(is_instance_valid(_suds.puddle), "en geeft gewoon een plas")


func test_dood_tijdens_het_dweilen() -> void:
	add_floor(30.0)
	_add_bucket()
	var cleaner := _cleaner(Vector3(0.3, 0, 1.0))
	_sabotage.perform(_person(Vector3(0, 0, 0.9)))
	check(await until(func() -> bool: return _suds._work > 0.5, 15.0), "hij dweilt")
	cleaner.health.take_damage(INF, &"test")
	await steps(120)
	check(is_instance_valid(_suds.puddle), "de rest van de plas blijft liggen")
	check(cleaner.look.action == CharacterLook.Action.DEAD, "hij ligt")


func test_emmer_volgt_op_de_verdieping() -> void:
	await _run_floor(11)


func test_emmer_volgt_in_een_echte_ronde() -> void:
	await _run_floor(7, true)


## Ruim vier minuten kantoor. De speler stoot de emmer om zodra hij bij het losse
## raam staat, en later nog eens waar hij dan is.
func _run_floor(staff_seed: int, in_round: bool = false) -> void:
	var level: Node3D
	_suds = SUDS.instantiate()
	if in_round:
		# Met getuigen, HUD en dossier. Het personeel komt pas na het laden.
		level = LEVEL.instantiate()
		level.get_node("Round").set("with_furniture_accidents", false)
		(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
		_bucket = level.get_node("Floor/Rooms/Toiletten/Furniture/Bucket")
		stage.add_child(level)
		_bucket.add_child(_suds)
		await until(func() -> bool: return _suds.cleaner != null, 10.0)
	else:
		level = FLOOR.instantiate()
		level.set_script(null)
		stage.add_child(level)
		_bucket = level.get_node("Rooms/Toiletten/Furniture/Bucket")
		_bucket.add_child(_suds)
		var spawner := StaffSpawner.new()
		spawner.staff_seed = staff_seed
		spawner.autostart = false
		level.add_child(spawner)
		spawner.spawn()
	_sabotage = _suds.get_node("Sabotage")
	var cleaner := _suds.cleaner
	check(cleaner != null, "schoonmaker gevonden")
	# Geen speler, anders gaan getuigen erachteraan.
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
			check(gap < 1.6, "emmer staat bij hem (%.1f m)" % gap)
			rooms[OfficeRoom.at(get_tree(), _bucket.global_position).name] = true
			var by_window := _flat(_bucket.global_position - window).length() < 3.6
			if (tips == 0 and by_window) or (tips == 1 and second > 150):
				tips += 1
				# Alsof de speler achter de emmer staat en naar het raam kijkt.
				var aim := _flat(window - _bucket.global_position)
				actor.rotation.y = atan2(-aim.x, -aim.z)
				check(_sabotage.perform(actor), "omstoten lukt")
				await steps(1)
				_suds.puddle.person_slipped.connect(func(_who: Person) -> void: falls[0] += 1)
				_sabotage.restored.connect(func() -> void: refills.append(second), CONNECT_ONE_SHOT)
				if tips == 1:
					await steps(65)
					check(_flat(_suds.puddle.center() - window).length() < 2.0, "plas ligt bij het raam (%s)" % _suds.puddle.center())
		for person: Person in get_tree().get_nodes_in_group("staff"):
			check(not person.health.is_dead, "%s is dood" % person.name)
			if not last.has(person) or person.global_position.distance_to(last[person]) > 0.4:
				last[person] = person.global_position
				moved_at[person] = second
			if second - moved_at[person] > 50:
				check(false, "%s staat stil bij %s (%s)" % [person.name, person.global_position, Routine.of(person).activity])
				moved_at[person] = second
	check(tips >= 2, "kon %d keer omstoten" % tips)
	check(refills.size() >= 1, "emmer opnieuw gevuld")
	check(rooms.has("Kantoortuin") and rooms.has("Kopieerruimte"), "emmer was in %s" % [rooms.keys()])
	print("    seed %d: %d keer uitgegleden, emmer in %s" % [staff_seed, falls[0], rooms.keys()])


func test_teksten() -> void:
	check(SudsPuddle.REPORTS.size() >= 5, "genoeg meldingen")
	for text in SudsPuddle.REPORTS:
		check(not text.format({"naam": "J. Bakker"}).contains("{"), "plekhouder ingevuld: " + text)
	check(String(SudsBucket.COMPLAINTS[2][0]).contains("melden"), "na drie keer gaat hij het melden")
