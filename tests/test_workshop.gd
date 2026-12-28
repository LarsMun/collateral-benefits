extends TestCase
## De werkplaats van de klusjesman: verboden gebied en de afgekeurde gasveer.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
## In de werkplaats, recht achter de deur.
const INSIDE := Vector3(3.6, 0, 2.35)
const LOBBY := Vector3(-1.2, 0, 2.35)

var _level: Node3D
var _player: Consultant
var _log: Array[StringName] = []


func _ready() -> void:
	Events.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	Events.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))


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
	return _level.get_node("Rooms/Werkplaats/Furniture/Workbench/RejectedBin/TakeGasSpring")


func test_ongezien_in_de_werkplaats_geeft_niets() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, LOBBY + Vector3.LEFT) # rug naar de deur
	await _seconds(4.0)
	check_equal(watcher.suspicion, 0.0, "geen verdenking")
	check(not watcher.has_warned and _log.is_empty(), "geen waarschuwing of alarm")


func test_buiten_de_werkplaats_is_niet_verdacht() -> void:
	await _load(Vector3(1.0, 0, 2.6))
	var watcher := _add_person(LOBBY, _player.global_position)
	await _seconds(3.0)
	check(watcher.suspicion == 0.0 and not watcher.has_warned, "voor de deur staan mag")


func test_door_de_deur_gezien_geeft_waarschuwing_en_dan_alarm() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, INSIDE)
	await _seconds(1.0)
	check(watcher.suspicion > 0.4 and not watcher.has_warned, "verdenking loopt op (%.2f)" % watcher.suspicion)
	await _seconds(1.0)
	check(watcher.has_warned, "na anderhalve seconde een waarschuwing")
	check(watcher.person.controller == watcher, "hij blijft staan kijken")
	await _seconds(3.0)
	check(_log.is_empty(), "nog geen alarm")
	await _seconds(2.0)
	check(_log.has(&"alarmed"), "blijven staan geeft alarm")


func test_op_tijd_weg_is_goed_en_terugkomen_niet() -> void:
	await _load(INSIDE)
	var watcher := _add_person(LOBBY, INSIDE)
	await _seconds(3.0)
	check(watcher.has_warned, "gewaarschuwd")
	_player.global_position = Vector3(1.2, 0, 2.8)
	await _seconds(1.0)
	check(_log.is_empty() and watcher.person.controller == null, "hij is weg, dus klaar")
	await _seconds(6.0)
	check(_log.is_empty(), "ook later geen alarm")
	_player.global_position = INSIDE
	await _seconds(1.0)
	check(_log.is_empty(), "eerst weer even kijken")
	await _seconds(1.0)
	check(_log.has(&"alarmed"), "de tweede keer meteen alarm")


func test_muur_blokkeert_het_zicht() -> void:
	await _load(Vector3(5.2, 0, 1.6))
	var south := _add_person(Vector3(5.2, 0, 4.9), _player.global_position) # over de gang
	var lobby := _add_person(Vector3(0.6, 0, 1.75), Vector3(5.2, 0, 1.0)) # naast de deur
	_player.global_position = Vector3(4.2, 0, 0.6)
	await _seconds(3.0)
	check(south.suspicion == 0.0 and not south.has_warned, "niet door de zuidmuur")
	check(lobby.suspicion == 0.0 and not lobby.has_warned, "niet door de deurmuur")


func test_bewaker_waarschuwt_ook_eerst() -> void:
	await _load(INSIDE)
	var guard := _add_person(LOBBY, INSIDE, StaffProfile.Job.GUARD)
	await _seconds(3.0)
	check(guard.has_warned and _log.is_empty(), "eerst een waarschuwing")
	await _seconds(4.5)
	check(_log.has(&"raised"), "dan de achtervolging")


func test_vaste_plekken_kijken_wel_en_niet_naar_de_gasveer() -> void:
	await _load(Vector3(3.0, 0, 0.75)) # bij de bak
	var bench: Spot = _level.get_node("Rooms/Werkplaats/WorkshopBench")
	var rest: Spot = _level.get_node("Rooms/Werkplaats/WorkshopBreak")
	var seen := {}
	for spot: Spot in [bench, rest]:
		var offset := _spring().global_position - spot.global_position
		offset.y = 0.0
		seen[spot] = rad_to_deg((-spot.global_basis.z).angle_to(offset)) < Watcher.SIGHT_ANGLE / 2.0
	check(seen[bench], "aan de werkbank ziet hij de gasveer")
	check(not seen[rest], "in de pauze zit hij er met de rug naartoe")
	var watcher := _add_person(rest.global_position, rest.global_position - rest.global_basis.z)
	await _seconds(2.0)
	check(not watcher.has_warned, "achter zijn rug kan de speler erbij")


func test_gasveer_pakken_en_terugkomen() -> void:
	await _load(Vector3(3.2, 0, 0.75))
	var spring := _spring()
	check_equal(spring.label, "afgekeurde gasveer meenemen", "tekst")
	check(Reach.flat_distance(_player.global_position, spring.global_position) < Pencil.REACH
			and not Reach.is_blocked(_player, spring.global_position), "binnen bereik")
	check(spring.model.visible and spring.can_be_done_by(_player), "hij ligt er")
	_player.set_physics_process(true)
	Input.action_press("interact")
	await _seconds(1.0)
	Input.action_release("interact")
	check(Items.of(_player).has(&"gas_spring"), "de speler heeft hem")
	check(not spring.model.visible and not spring.can_perform(), "de bak is leeg")
	_player.set_physics_process(false)
	_player.global_position = LOBBY
	await _seconds(1.5)
	check(not spring.model.visible, "zolang de speler hem heeft, ligt er geen nieuwe")
	Items.of(_player).remove(&"gas_spring")
	await _seconds(1.5)
	check(spring.model.visible and spring.can_perform(), "kwijt: er ligt er weer één")


func test_pakken_in_het_zicht_is_gewoon_betrapt() -> void:
	await _load(INSIDE)
	_add_person(LOBBY, INSIDE)
	await steps(5)
	_spring().perform(_player)
	await steps(5)
	check(_log.has(&"alarmed"), "door het deurgat gezien telt ook voor stelen")


func test_melding_in_beeld_zolang_je_er_bent() -> void:
	await _load(LOBBY)
	var notice: RestrictedNotice = _level.find_children("*", "RestrictedNotice", true, false)[0]
	check(not notice.is_shown(), "op de gang niet")
	_player.global_position = INSIDE
	await _seconds(0.5)
	check(notice.is_shown() and notice.visible, "binnen wel")


func test_storing_melden_wekt_geen_verdenking() -> void:
	await _load(Vector3(1.0, 0, 2.6))
	var watcher := _add_person(LOBBY, _player.global_position)
	await steps(5)
	var report := FaultReport.new()
	stage.add_child(report)
	Events.sabotage_started.emit(report, _player)
	await _seconds(1.0)
	Events.sabotage_stopped.emit(report, _player)
	check(watcher.suspicion == 0.0 and _log.is_empty(), "melden mag iedereen zien")


func test_klusjesman_werkt_of_rust_in_de_werkplaats() -> void:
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
		check(stop != null and stop.seconds == 20.0, "hij kan er terecht")
		if stop != null and stop.spot.name == HandymanRoutine.REST_SPOT:
			rests += 1
	check(rests > 80 and rests < 160, "ongeveer 40%% met zijn rug ernaartoe (%d van 300)" % rests)
