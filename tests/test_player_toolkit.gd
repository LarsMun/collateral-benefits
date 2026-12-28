extends TestCase
## Potlood, geruststellen en aanspreken.

const PLAYER := preload("res://people/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const ACTIONS: Array[StringName] = [&"interact", &"call_out", &"move_left", &"move_right"]

var _started: int = 0
var _stopped: int = 0


class FakeWitness:
	extends Node3D
	var calmed: int = 0

	func can_be_calmed_by(actor: Node3D) -> bool:
		return calmed == 0 and actor.global_position.distance_to(global_position) < 2.0

	func calm(_actor: Node3D) -> void:
		calmed += 1


func _ready() -> void:
	Events.sabotage_started.connect(func(_s: Sabotage, _a: Node3D) -> void: _started += 1)
	Events.sabotage_stopped.connect(func(_s: Sabotage, _a: Node3D) -> void: _stopped += 1)


func _player() -> Consultant:
	_release_all()
	_started = 0
	_stopped = 0
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	return player


func _release_all() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _sabotage(at: Vector3, work_time: float = 0.5) -> Sabotage:
	var sabotage := Sabotage.new()
	sabotage.label = "gasveer losdraaien"
	sabotage.work_time = work_time
	sabotage.position = at
	stage.add_child(sabotage)
	return sabotage


func _wall(at: Vector3, group: StringName) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.3, 0.2)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var parent := Node3D.new() # net als in de levels: de groep zit op de ouder
	parent.add_to_group(group)
	parent.position = at + Vector3.UP * 0.65
	parent.add_child(body)
	stage.add_child(parent)


func _staff(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.profile = StaffProfile.new()
	stage.add_child(person)
	person.add_to_group("staff")
	return person


func _press(action: StringName) -> void:
	Input.action_press(action)
	await steps(2)
	Input.action_release(action)
	await steps(2)


func test_vasthouden_voert_uit() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	check_equal(player.pencil.prompt, "gasveer losdraaien", "prompt")
	Input.action_press("interact")
	await steps(15)
	check(player.pencil.is_working() and not sabotage.is_done, "is bezig")
	check(player.pencil.progress > 0.2 and player.pencil.progress < 0.8, "ring loopt")
	check_equal(player.look.action, CharacterLook.Action.INTERACT, "beweging")
	await steps(30)
	check(sabotage.is_done, "uitgevoerd")
	check(-player.global_basis.z.x > 0.9, "kijkt naar het voorwerp")
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	await steps(10)
	check_equal(player.pencil.prompt, "", "prompt weg")
	check(player.look.action != CharacterLook.Action.INTERACT, "beweging stopt")
	_release_all()


func test_vasthouden_begint_niet_aan_het_volgende() -> void:
	_player()
	_sabotage(Vector3(0.8, 0.5, 0.0), 0.2)
	var second := _sabotage(Vector3(-1.0, 0.5, 0.0), 0.2)
	await steps(4)
	Input.action_press("interact")
	await steps(60)
	check(not second.is_done, "tweede wacht op een nieuwe druk")
	check_equal(_started, 1, "één keer begonnen")
	_release_all()


func test_loslaten_breekt_af() -> void:
	_player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	Input.action_release("interact")
	await steps(60)
	check(not sabotage.is_done, "niet uitgevoerd")
	check_equal([_started, _stopped], [1, 1], "begin en einde")


func test_weglopen_breekt_af() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	var before := player.global_position
	check(before.length() < 0.05, "staat stil tijdens het werk")
	Input.action_press("move_left")
	await steps(5)
	check(not player.pencil.is_working(), "bewegen breekt af")
	Input.action_release("move_left")
	await steps(60)
	check(not sabotage.is_done, "niet uitgevoerd")
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	_release_all()


func test_meegenomen_worden_breekt_af() -> void:
	var player := _player()
	_sabotage(Vector3(1.0, 0.5, 0.0), 2.0)
	await steps(4)
	Input.action_press("interact")
	await steps(5)
	player.global_position = Vector3(-3, 0, 0)
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	_release_all()


func test_doodgaan_breekt_af() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	player.health.take_damage(INF, &"test")
	await steps(60)
	check(not sabotage.is_done, "niet uitgevoerd")
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	check_equal(player.look.action, CharacterLook.Action.DEAD, "ligt")
	_release_all()


func test_doodgaan_door_eigen_werk_meldt_een_keer() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0), 0.1)
	sabotage.performed.connect(func() -> void: player.health.take_damage(INF, &"test"))
	await steps(4)
	Input.action_press("interact")
	await steps(20)
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	_release_all()


func test_opgepakt_breekt_af() -> void:
	var player := _player()
	_sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	Events.player_caught.emit(null)
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	Input.action_press("move_left")
	await steps(20)
	check(player.global_position.length() < 0.1, "loopt niet meer")
	_release_all()


func test_verdwenen_voorwerp_breekt_af() -> void:
	_player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	sabotage.queue_free()
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "begin en einde")
	_release_all()


func test_muur_blokkeert_en_bureau_niet() -> void:
	var player := _player()
	_sabotage(Vector3(0.0, 0.5, -1.2))
	_wall(Vector3(0.0, 0.0, -0.7), &"nav_dynamic")
	await steps(4)
	check(not player.pencil.prompt.is_empty(), "over een bureau heen kan")
	_wall(Vector3(0.0, 0.0, -0.7), &"nav_static")
	await steps(4)
	check(player.pencil.prompt.is_empty(), "door een muur niet")


func test_dichtstbijzijnde_en_bereik() -> void:
	var player := _player()
	_sabotage(Vector3(0.0, 0.5, 1.6)).label = "te ver"
	await steps(4)
	check_equal(player.pencil.prompt, "", "te ver weg")
	_sabotage(Vector3(0.0, 0.5, 1.2)).label = "ver"
	_sabotage(Vector3(0.9, 0.5, 0.0)).label = "dichtbij"
	await steps(4)
	check_equal(player.pencil.prompt, "dichtbij", "dichtstbijzijnde")


func test_geruststellen_gaat_voor() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(0.5, 0.5, 0.0), 0.1)
	var witness := FakeWitness.new()
	witness.position = Vector3(1.2, 0.0, 0.0)
	stage.add_child(witness)
	witness.add_to_group("witnesses")
	await steps(4)
	check_equal(player.pencil.prompt, Texts.one("ACTION_CALM"), "prompt")
	Input.action_press("interact")
	await steps(30)
	check_equal(witness.calmed, 1, "één druk is genoeg")
	check(not sabotage.is_done and _started == 0, "saboteren begint niet vanzelf")
	Input.action_release("interact")
	await steps(3)
	Input.action_press("interact")
	await steps(20)
	check(sabotage.is_done, "daarna wel")
	_release_all()


func test_aanspreken_houdt_op_en_laat_los() -> void:
	_player()
	var routine := RefCounted.new()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	var behind := _staff(Vector3(0.0, 0.0, 2.0))
	person.take_control(routine, 0)
	person.rotation.y = 0.0
	await steps(4)
	await _press(&"call_out")
	check(person.controller is CallOut, "wordt opgehouden")
	check(behind.controller == null, "achter je telt niet")
	check(not person.take_control(routine, 0), "dagritme wacht")
	await steps(80)
	check(-person.global_basis.z.z > 0.95, "kijkt je aan")
	check(person.controller is CallOut, "nog steeds")
	await steps(90)
	check(person.controller == null, "weer vrij")
	await _press(&"call_out")
	check(person.controller == null, "afkoeltijd")
	await steps(200)
	await _press(&"call_out")
	check(person.controller is CallOut, "kan weer")


func test_zittende_blijft_zitten() -> void:
	_player()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	await steps(2)
	person.sit_at(Transform3D(Basis(), Vector3(0.0, 0.0, -3.0)), CharacterLook.Action.TYPE)
	await steps(4)
	await _press(&"call_out")
	await steps(5)
	check(person.is_seated, "blijft zitten")
	check_equal(person.look.action, CharacterLook.Action.SIT, "stopt met typen")
	await steps(170)
	check(person.is_seated and person.controller == null, "zit nog, weer vrij")
	check_equal(person.look.action, CharacterLook.Action.TYPE, "typt verder")


func test_verlies_van_controle_laat_meteen_los() -> void:
	var player := _player()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	await steps(4)
	await _press(&"call_out")
	var fright := RefCounted.new()
	person.take_control(fright, 20)
	person.walk_to(Vector3(3.0, 0.0, -3.0))
	var call_out: CallOut = player.get_node("CallOut")
	check(call_out.listener == null, "meteen los")
	await steps(200)
	check(person.controller == fright, "schrik houdt hem")


func test_notities_en_oordeel() -> void:
	var player := _player()
	var seen := _staff(Vector3(0.0, 0.0, 4.0))
	_staff(Vector3(0.0, 0.0, 8.0))
	_staff(Vector3(4.0, 0.0, -4.0))
	_wall(Vector3(3.0, 0.0, -3.0), &"nav_static")
	await steps(30)
	check_equal(player.notebook.entries.size(), 1, "alleen wie dichtbij en zichtbaar is")
	var entry := player.notebook.entry_of(seen.profile)
	check(entry != null, "de juiste")
	player.notebook.toggle_mark(entry, Notebook.Mark.SUSPECT)
	check_equal(entry.mark, Notebook.Mark.SUSPECT, "verdacht")
	player.notebook.toggle_mark(entry, Notebook.Mark.SUSPECT)
	check_equal(entry.mark, Notebook.Mark.NONE, "weer weg")
