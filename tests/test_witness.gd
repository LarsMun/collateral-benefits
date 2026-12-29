extends TestCase
## Betrapt worden: getuigen, geruststellen, alarm en bewaking.

const PERSON := preload("res://people/person.tscn")
const CONSULTANT := preload("res://people/consultant.tscn")
const FLOOR := preload("res://office/office_floor.tscn")

var _log: Array[StringName] = []
var _player: Consultant
var _sabotage: Sabotage


func _ready() -> void:
	Events.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	Events.person_calmed.connect(func(_p: Person) -> void: _log.append(&"calmed"))
	Events.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))
	Events.alarm_cleared.connect(func() -> void: _log.append(&"cleared"))


# --- Hulpjes ---

func _setup(player_at: Vector3) -> void:
	add_floor(80.0)
	_add_routes(39.0)
	_add_player(player_at)
	_begin()


func _begin() -> void:
	_log.clear()
	_sabotage = Sabotage.new()
	stage.add_child(_sabotage)


## Vlak veld om over te lopen.
func _add_routes(half: float) -> void:
	var region := NavigationRegion3D.new()
	var routes := NavigationMesh.new()
	routes.vertices = PackedVector3Array([Vector3(-half, 0.5, -half), Vector3(half, 0.5, -half),
			Vector3(half, 0.5, half), Vector3(-half, 0.5, half)])
	routes.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = routes
	stage.add_child(region)
	# Net als in office/navigation.gd: anders blijft de kaart hangen voor de volgende test.
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(), false)


## De speler, zonder toetsen en camera. De test verplaatst hem zelf.
func _add_player(at: Vector3) -> void:
	_player = CONSULTANT.instantiate()
	_player.position = at
	stage.add_child(_player)
	_player.set_physics_process(false)
	_player.health.damaged.connect(func(_amount: float) -> void: _log.append(&"hit"))


## Iemand op een plek, kijkend naar een punt.
func _add_person(at: Vector3, looks_at: Vector3, job := StaffProfile.Job.EMPLOYEE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	var offset := looks_at - at
	person.rotation.y = atan2(-offset.x, -offset.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	stage.add_child(person)
	Watcher.attach_to(person)
	return person


func _add_guard_spot(at: Vector3) -> void:
	var spot := Spot.new()
	spot.kind = Spot.Kind.GUARD
	spot.position = at
	stage.add_child(spot)


func _add_block(at: Vector3, size: Vector3, layer: int = 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = at + Vector3.UP * size.y / 2.0
	stage.add_child(body)


func _sabotage_for(seconds: float) -> void:
	Events.sabotage_started.emit(_sabotage, _player)
	await steps(roundi(seconds * 60.0))
	Events.sabotage_stopped.emit(_sabotage, _player)


func _logged(what: StringName) -> Callable:
	return func() -> bool: return _log.has(what)


## Laat de speler zelf lopen op zijn eigen snelheid, langs vaste punten.
func _walk_player(points: Array[Vector3]) -> void:
	for point in points:
		while _player.global_position.distance_to(point) > 0.05 and not _log.has(&"hit"):
			_player.global_position = _player.global_position.move_toward(
					point, _player.speed * Consultant.HURRY / 60.0)
			await get_tree().physics_frame


# --- Zien ---

func test_speler_zit_in_de_groep_player() -> void:
	_setup(Vector3.ZERO)
	check(_player.is_in_group("player"), "consultant hoort in de groep player")


func test_ziet_sabotage_recht_voor_zich() -> void:
	_setup(Vector3(0, 0, -4))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(_log.has(&"alarmed"), "hij ziet het")
	check(person.controller == Watcher.of(person), "schrik neemt de besturing over")


func test_rondlopen_is_niet_verdacht() -> void:
	_setup(Vector3(0, 0, -2))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(120)
	check_equal(Watcher.of(person).suspicion, 0.0, "geen verdenking zonder sabotage")
	check(_log.is_empty(), "geen meldingen")


func test_met_de_rug_te_ver_of_achter_een_muur_ziet_hij_niets() -> void:
	_setup(Vector3(0, 0, -4))
	_add_person(Vector3(0, 0, -6), Vector3(0, 0, -20)) # rug naar de speler
	_add_person(Vector3(0, 0, 6), Vector3(0, 0, -4)) # tien meter weg
	_add_person(Vector3(5, 0, -4), Vector3(0, 0, -4)) # achter de muur
	_add_block(Vector3(3, 0, -4), Vector3(0.3, 1.3, 4))
	_add_person(Vector3(-5, 0, -4), Vector3(0, 0, -4)) # achter een whiteboard
	_add_block(Vector3(-3, 0, -4), Vector3(0.5, 1.8, 2), 4)
	await steps(5)
	await _sabotage_for(2.0)
	Events.sabotage_performed.emit(_sabotage, _player)
	await steps(5)
	check(_log.is_empty(), "niemand kan dit zien, kreeg %s" % [_log])


func test_laag_meubel_blokkeert_niet() -> void:
	_setup(Vector3(0, 0, -4))
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	_add_block(Vector3(0, 0, -2), Vector3(2, 1.2, 0.1), 4)
	await steps(5)
	await _sabotage_for(1.0)
	check(_log.has(&"alarmed"), "over een bureauschot heen zie je alles")


func test_andere_ruimte_telt_niet() -> void:
	_setup(Vector3(0, 0, -4))
	var room := OfficeRoom.new()
	room.position = Vector3(0, 0, -5)
	room.size = Vector2(6, 6)
	stage.add_child(room)
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.5)
	check(_log.is_empty(), "vanaf de gang kijkt hij niet naar binnen")


func test_op_tijd_stoppen_geeft_geen_alarm() -> void:
	_setup(Vector3(0, 0, -5))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(0.25)
	check(Watcher.of(person).suspicion > 0.2, "verdenking liep op")
	await steps(120)
	check_equal(Watcher.of(person).suspicion, 0.0, "verdenking zakt weer weg")
	check(_log.is_empty(), "geen alarm")


func test_dichtbij_gaat_sneller() -> void:
	_setup(Vector3(0, 0, -4))
	var near := _add_person(Vector3(0, 0, -2.5), Vector3(0, 0, -4))
	var far := _add_person(Vector3(0, 0, 4), Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(0.2)
	check(Watcher.of(near).suspicion > Watcher.of(far).suspicion * 1.3, "dichtbij sneller")


# --- Alarm en geruststellen ---

func test_getuige_rent_naar_bewaking_en_slaat_alarm() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(30, 0, 30))
	_add_guard_spot(Vector3(0, 0, 8))
	_add_person(Vector3(2, 0, 9), Vector3(2, 0, 20), StaffProfile.Job.GUARD)
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(not _log.has(&"raised"), "eerst nog rennen")
	check(await until(_logged(&"raised"), 10.0), "alarm bij de bewaking")
	check(person.global_position.distance_to(Vector3(0, 0, 8)) < 1.0, "dichtstbijzijnde plek")
	check(GuardDuty.any_active(get_tree()), "bewaker komt in actie")
	check(await until(func() -> bool: return person.controller == null, 5.0), "daarna weer vrij")
	check_equal(person.walk_speed, 1.6, "en op gewone snelheid")


func test_kalmeren_werkt_een_keer() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 25))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	var witness: Witness = Watcher.of(person)
	await steps(5)
	check(not witness.can_be_calmed_by(_player), "niets aan de hand")
	await _sabotage_for(1.0)
	check(not witness.calm(_player), "te ver weg")
	_player.global_position = person.global_position + Vector3(0, 0, -1.2)
	check(get_tree().get_nodes_in_group("witnesses").has(witness), "vindbaar in de groep")
	check(witness.calm(_player), "hij gelooft het")
	check_equal(_log, [&"alarmed", &"calmed"] as Array[StringName], "meldingen")
	check(await until(func() -> bool: return person.controller == null, 5.0), "daarna weer vrij")
	person.rotation.y = 0.0
	await steps(60)
	person.rotation.y = 0.0
	await _sabotage_for(1.0)
	check_equal(_log.count(&"alarmed"), 2, "hij betrapt de speler opnieuw")
	check(not witness.can_be_calmed_by(_player), "tweede keer lukt niet")
	check(not witness.calm(_player), "ook niet met aandringen")
	check(await until(_logged(&"raised"), 20.0), "alarm volgt alsnog")


func test_dood_onderweg_geeft_geen_alarm() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 10))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	await steps(90)
	person.health.take_damage(INF, &"test")
	await steps(400)
	check_equal(_log, [&"alarmed"] as Array[StringName], "geen melding meer")


func test_zonder_levende_bewaker_vervalt_het_alarm() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 4))
	var guard := _add_person(Vector3(2, 0, 30), Vector3(2, 0, 40), StaffProfile.Job.GUARD)
	guard.health.take_damage(INF, &"test")
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(await until(_logged(&"cleared"), 15.0), "alarm vervalt")
	check(_log.has(&"raised"), "er was wel een melding")
	check(not _log.has(&"hit"), "niemand kwam")


func test_dode_maakt_nerveus_maar_speler_niet_verdacht() -> void:
	_setup(Vector3(1, 0, -4))
	var victim := _add_person(Vector3(0, 0, -4), Vector3.ZERO)
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	victim.health.take_damage(INF, &"test")
	check(await until(func() -> bool: return person.controller != null, 2.0), "schrikt")
	check(await until(func() -> bool: return person.controller == null, 4.0), "en gaat weer door")
	check(Watcher.of(person).nervous, "is nu nerveuzer")
	check(_log.is_empty(), "geen melding over de speler")


# --- Security ---

func test_bewaker_slaat_stilstaande_speler() -> void:
	_setup(Vector3(0, 0, -4))
	var guard := _add_person(Vector3(0, 0, 12), Vector3(0, 0, 20), StaffProfile.Job.GUARD)
	Events.alarm_raised.emit(null)
	check(guard.walk_speed > 1.6 and guard.walk_speed < _player.speed * Consultant.HURRY, "sneller dan lopen, langzamer dan de speler")
	check(await until(_logged(&"hit"), 15.0), "geslagen")
	check(guard.global_position.distance_to(_player.global_position) <= 1.8, "vlakbij")
	check_equal(_player.health.last_cause, &"baton", "met zijn stok")


func test_bewaker_die_het_zelf_ziet_gaat_meteen() -> void:
	_setup(Vector3(0, 0, -7))
	_add_person(Vector3.ZERO, Vector3(0, 0, -4), StaffProfile.Job.GUARD)
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(_log, [&"raised"] as Array[StringName], "alarm zonder tussenkomst")
	check(await until(_logged(&"hit"), 6.0), "geslagen")


func test_dode_bewaker_beeindigt_alarm() -> void:
	_setup(Vector3(0, 0, -20))
	var guard := _add_person(Vector3.ZERO, Vector3(0, 0, 20), StaffProfile.Job.GUARD)
	Events.alarm_raised.emit(null)
	await steps(30)
	guard.health.take_damage(INF, &"test")
	check(_log.has(&"cleared"), "alarm voorbij")


func test_verlies_van_zicht_eindigt_met_alarm_cleared() -> void:
	_setup(Vector3(0, 0, -4))
	var guard := _add_person(Vector3(0, 0, 4), Vector3(0, 0, -4), StaffProfile.Job.GUARD)
	Events.alarm_raised.emit(null)
	await steps(20)
	check_equal((Watcher.of(guard) as GuardDuty).state, GuardDuty.State.CHASE, "ziet hem")
	# Weg uit beeld, achter hoge schermen.
	_player.global_position = Vector3(20, 0, 20)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		_add_block(_player.global_position + side * 1.5,
				Vector3(0.2, 1.8, 3.2) if side.z == 0.0 else Vector3(3.2, 1.8, 0.2), 4)
	await steps(20 * 60) # hij loopt eerst nog naar de plek waar hij de speler verwacht
	check(not _log.has(&"cleared"), "zoekt nog")
	check(await until(_logged(&"cleared"), 10.0), "geeft het op")
	check(guard.controller == null and guard.walk_speed == 1.6, "weer gewoon aan het werk")


# --- Op de verdieping ---

func _load_office() -> void:
	var before := Node.get_orphan_node_ids()
	var level: Node3D = FLOOR.instantiate()
	before.append(level.get_instance_id())
	level.set_script(null)
	free_unused(level.get_node("Player"), before)
	free_unused(level.get_node("CameraRig"), before)
	stage.add_child(level)
	var region: NavigationRegion3D = level.get_node("Navigation")
	check(await until(func() -> bool:
		return NavigationServer3D.map_get_path(region.get_navigation_map(),
				Vector3(-16, 0, -7), Vector3(17, 0, 4), true).size() > 2, 10.0), "looproutes")


func test_kantoor_van_getuige_tot_bewaker() -> void:
	await _load_office()
	_add_player(Vector3(-8, 0, -10.6))
	_begin()
	var guard_at := Spot.of_kind(get_tree(), Spot.Kind.GUARD)[0].global_position
	_add_person(guard_at, guard_at + Vector3.FORWARD, StaffProfile.Job.GUARD)
	var person := _add_person(Vector3(-3, 0, -10.6), _player.position)
	_add_person(Vector3(-8, 0, -5), _player.position) # gang, achter de muur
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(_log.count(&"alarmed"), 1, "alleen wie in de kantoortuin staat")
	check(await until(_logged(&"raised"), 30.0), "getuige haalt de bewaking")
	var room := OfficeRoom.at(get_tree(), person.global_position)
	check(room != null and room.name == &"Security", "hij staat bij de bewaking")
	check(await until(_logged(&"hit"), 40.0), "bewaker slaat de stilstaande speler")


func test_kantoor_ontkomen_kan() -> void:
	await _load_office()
	_add_player(Vector3(-2, 0, 4.8))
	_begin()
	var guard := _add_person(Vector3(2, 0, 4.8), Vector3(-2, 0, 4.8), StaffProfile.Job.GUARD)
	await steps(5)
	await _sabotage_for(0.7)
	check(_log.has(&"raised"), "bewaker zag het")
	# Om de kern heen en dan ver weg een ruimte in. Geen heel rondje: dan loopt
	# hij de hijgende bewaker van achteren in de armen.
	var route: Array[Vector3] = [Vector3(-10.8, 0, 4.8), Vector3(-10.8, 0, -4.8)]
	var hideout := Spot.of_kind(get_tree(), Spot.Kind.SMOKE)[0].global_position
	for point in NavigationServer3D.map_get_path(
			guard.agent.get_navigation_map(), route[-1], hideout, true):
		route.append(Vector3(point.x, 0.0, point.z))
	await _walk_player(route)
	check(not _log.has(&"hit"), "niet geraakt tijdens het rennen")
	var gap := guard.global_position.distance_to(_player.global_position)
	check(gap > 8.0, "voorsprong was %.1f" % gap)
	check(await until(_logged(&"cleared"), 60.0), "bewaker geeft het op")
	check(not _log.has(&"hit"), "ontkomen")


func test_kantoor_buiten_beeld_blijven_wist_het_alarm() -> void:
	await _load_office()
	_add_player(Vector3(-17, 0, 2))
	_begin()
	var at := Vector3(8, 0, -8)
	var witness := _add_person(at, Vector3(8, 0, -13))
	Watcher.of(witness).seen_at = Vector3(7, 0, -8)
	_add_person(Vector3(11, 0, -4.5), Vector3(11, 0, 5), StaffProfile.Job.GUARD)
	seed(4)
	Events.alarm_raised.emit(witness)
	check(await until(_logged(&"cleared"), 30.0), "zoektocht eindigt")
	check(not _log.has(&"hit"), "speler zat ver weg")
