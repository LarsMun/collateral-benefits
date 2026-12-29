extends TestCase
## Wat de speler rechtstreeks met mensen doet: neerslaan, fouilleren, slepen,
## opbergen en afronden.

const PLAYER := preload("res://people/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const CLOSET := preload("res://office/furniture/broom_closet.tscn")
const LEVEL := preload("res://office/play_office.tscn")
const HUD := preload("res://ui/office_hud.tscn")
const KEYS: Array[StringName] = [&"interact", &"move_left", &"move_right", &"move_up", &"move_down", &"hurry"]

var _player: Consultant
var _log: Array[StringName] = []


func _ready() -> void:
	Events.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	Events.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))
	Events.alarm_cleared.connect(func() -> void: _log.append(&"cleared"))
	Events.player_caught.connect(func(_g: Person) -> void: _log.append(&"caught"))
	Events.sabotage_started.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"started"))
	Events.sabotage_stopped.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"stopped"))


# --- Hulpjes ---

## De speler staat op `at` en kijkt naar -Z.
func _setup(at: Vector3) -> void:
	_release()
	_log.clear()
	add_floor(60.0)
	_player = PLAYER.instantiate()
	_player.position = at
	stage.add_child(_player)


func _release() -> void:
	for key in KEYS:
		Input.action_release(key)


## Kijkt naar -Z, tenzij anders gezegd.
func _person(at: Vector3, angle: float = 0.0, job := StaffProfile.Job.EMPLOYEE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.rotation.y = angle
	person.profile = StaffProfile.new()
	person.profile.job = job
	stage.add_child(person)
	person.add_to_group("staff")
	PersonActions.attach_to(person)
	return person


func _witness(at: Vector3, looks_at: Vector3, job := StaffProfile.Job.EMPLOYEE) -> Person:
	var offset := looks_at - at
	var person := _person(at, atan2(-offset.x, -offset.z), job)
	Watcher.attach_to(person)
	return person


func _guard_spot(at: Vector3) -> void:
	var spot := Spot.new()
	spot.kind = Spot.Kind.GUARD
	spot.position = at
	stage.add_child(spot)


func _wall(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.add_to_group("nav_static")
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	stage.add_child(body)


func _hold(seconds: float) -> void:
	Input.action_press("interact")
	await steps(roundi(seconds * 60.0))
	Input.action_release("interact")
	await steps(3)


func _prompt_is(text: String) -> Callable:
	return func() -> bool: return _player.pencil.prompt == text


## Neergeslagen en stil.
func _down(person: Person) -> void:
	person.knock_out(KnockOut.SECONDS)
	await until(func() -> bool: return PersonActions.of(person).is_lying(), 4.0)


func _place_at(sabotage: Sabotage) -> void:
	_player.global_position = Vector3(sabotage.global_position.x, 0, sabotage.global_position.z) + Vector3(0.25, 0, 0)
	await steps(4)


## Loopt met de toetsen, zonder camera is dat gewoon langs de assen.
func _walk(key: StringName, condition: Callable, seconds: float) -> bool:
	Input.action_press(key)
	var done := await until(condition, seconds)
	Input.action_release(key)
	return done


# --- Neerslaan ---

func test_van_achteren_wel_van_voren_niet() -> void:
	_setup(Vector3(0, 0, -0.9)) # hij kijkt de speler aan
	var person := _person(Vector3.ZERO)
	await steps(40)
	check_equal(_player.pencil.prompt, "", "van voren niets")
	await _hold(0.6)
	check(not person.is_helpless(), "staat nog")
	_player.global_position = Vector3(0.95, 0, 0)
	await steps(40)
	check_equal(_player.pencil.prompt, "", "van opzij niets")
	_player.global_position = Vector3(0, 0, 0.9)
	await steps(5)
	check_equal(_player.pencil.prompt, "", "niet meteen")
	await steps(25)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_KNOCK_OUT"), "van achteren wel")
	await _hold(0.6)
	check(person.is_unconscious() and not person.health.is_dead, "bewusteloos")
	check_equal(_log.count(&"started"), 1, "één keer begonnen")
	check_equal(_log.count(&"stopped"), 1, "en één keer klaar")


func test_langslopen_geeft_geen_prompt_achternalopen_wel() -> void:
	_setup(Vector3(-2.5, 0, 0.8))
	var person := _person(Vector3.ZERO)
	var seen := [false]
	await _walk(&"move_right", func() -> bool:
		seen[0] = seen[0] or _player.pencil.prompt != ""
		return _player.global_position.x > 2.0, 5.0)
	check(not seen[0], "wie langsloopt, ziet niets")
	_player.global_position = Vector3(0, 0, 1.0)
	person.walk_to(Vector3(0, 0, -12))
	Input.action_press("move_up")
	check(await until(_prompt_is(Texts.one("ACTION_KNOCK_OUT")), 2.0), "achter hem aan wel")
	Input.action_press("interact")
	check(await until(person.is_helpless, 1.0), "ook lopend raak")
	_release()


func test_niet_zittend_en_niet_bij_een_jagende_bewaker() -> void:
	_setup(Vector3(0, 0, 0.9))
	var person := _person(Vector3.ZERO, 0.0, StaffProfile.Job.GUARD)
	person.sit_at(Transform3D.IDENTITY)
	await steps(30)
	check_equal(_player.pencil.prompt, "", "zittend niet")
	person.act(CharacterLook.Action.IDLE)
	var actions := PersonActions.of(person)
	await steps(40)
	check(actions.knock_out.can_perform(), "een rustige bewaker kan")
	var duty := Watcher.attach_to(person) as GuardDuty
	duty.state = GuardDuty.State.GO_LOOK
	check(not actions.knock_out.can_perform(), "een jagende niet")
	duty.state = GuardDuty.State.OFF


func test_dichterbij_staande_sabotage_gaat_voor() -> void:
	_setup(Vector3(0, 0, 1.0))
	_person(Vector3.ZERO)
	var other := Sabotage.new()
	other.position = Vector3(0.5, 0, 1.2)
	stage.add_child(other)
	await steps(40)
	check_equal(_player.pencil.prompt, Texts.one(other.label), "het voorwerp eerst")


func test_getuige_ziet_neerslaan() -> void:
	_setup(Vector3(0, 0, 0.9))
	_person(Vector3.ZERO)
	_witness(Vector3(4, 0, 0.5), Vector3(0, 0, 0.5))
	await steps(25)
	await _hold(0.6)
	check(_log.has(&"alarmed"), "getuige schrikt")


# --- Op de grond ---

func test_fouilleren_en_de_plek_bepaalt_wat_e_doet() -> void:
	_setup(Vector3(3, 0, 3))
	stage.add_child(HUD.instantiate())
	var person := _person(Vector3.ZERO)
	Items.of(person).add(&"wrench")
	await _down(person)
	var actions := PersonActions.of(person)
	var feet_first := {actions.frisk: Texts.one("ACTION_FRISK"), actions.drag: Texts.one("ACTION_DRAG"),
			actions.review: Texts.one("ACTION_REVIEW")}
	for sabotage: Sabotage in feet_first:
		await _place_at(sabotage)
		check_equal(_player.pencil.prompt, feet_first[sabotage], "prompt per plek")
	await _place_at(actions.frisk)
	check_equal(_player.pencil.alternatives.size(), 2, "de andere twee staan erbij")
	await _hold(1.0)
	check(Items.of(_player).has(&"wrench"), "speler heeft de sleutel")
	check(not Items.of(person).has(&"wrench"), "hij niet meer")
	await steps(20)
	check(stage.find_child("Pocket", true, false).visible, "vakje in beeld")
	check(_player.pencil.prompt != Texts.one("ACTION_FRISK"), "niets meer te halen")


func test_collega_wekt_een_bewusteloze() -> void:
	_setup(Vector3(9, 0, 9))
	var person := _person(Vector3.ZERO)
	var colleague := _witness(Vector3(4, 0, 0), Vector3.ZERO)
	await _down(person)
	check(await until(func() -> bool: return not person.is_unconscious(), 10.0), "wakker gemaakt")
	check(colleague.global_position.distance_to(person.global_position) < 2.0, "hij kwam erheen")
	check(not _log.has(&"alarmed") and not _log.has(&"raised"), "zonder alarm")
	await steps(150)
	check(not person.look.is_busy(), "staat weer")
	check(colleague.controller == null and person.controller == null, "allebei weer vrij")


func test_potlood_geeft_alarm_een_ongeval_niet() -> void:
	for cause: StringName in [PencilReview.CAUSE, &"office_chair"]:
		_setup(Vector3(3, 0, 3))
		var person := _person(Vector3.ZERO)
		await _down(person)
		if cause == PencilReview.CAUSE:
			await _place_at(PersonActions.of(person).review)
			await _hold(1.4)
			check_equal(person.health.last_cause, cause, "oorzaak")
		else:
			person.health.take_damage(INF, cause)
		check(person.health.is_dead, "dood")
		_player.global_position = Vector3(25, 0, 25)
		_guard_spot(Vector3(8, 0, 0))
		_witness(Vector3(4, 0, 0), Vector3.ZERO)
		var guard := _witness(Vector3(9, 0, 1), Vector3(20, 0, 1), StaffProfile.Job.GUARD)
		_log.clear()
		if cause == PencilReview.CAUSE:
			check(await until(func() -> bool: return _log.has(&"raised"), 12.0), "bewaking gebeld")
			check(await until(func() -> bool: return guard.global_position.distance_to(person.global_position) < 3.0, 10.0), "bewaker gaat naar het lichaam")
			check(await until(func() -> bool: return _log.has(&"cleared"), 40.0), "en geeft het op")
			check(not _log.has(&"caught"), "de speler is niet gepakt")
			_log.clear()
			await steps(300)
			check(not _log.has(&"raised"), "één melding per lichaam")
		else:
			await steps(400)
			check(not _log.has(&"alarmed") and not _log.has(&"raised"), "een ongeval is geen alarm")
		for child in stage.get_children():
			child.free()


# --- Slepen ---

## Pakt de voeten en geeft de grip terug.
func _grab(person: Person) -> BodyGrip:
	await _down(person)
	var feet := PersonActions.of(person).drag.global_position
	_player.global_position = Vector3(feet.x, 0, feet.z - 0.4)
	await steps(4)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_DRAG"), "bij de voeten")
	await _hold(0.4)
	check(_player.grip.is_dragging(), "heeft hem vast")
	return _player.grip


func test_slepen_door_een_deur() -> void:
	_setup(Vector3(0, 0, -3))
	# Muur dwars met een deur van 1,5 m. Hij ligt opzij, dus er moet een hoek om.
	_wall(Vector3(-3.75, 1.5, -3), Vector3(6, 3, 0.25))
	_wall(Vector3(3.75, 1.5, -3), Vector3(6, 3, 0.25))
	var person := _person(Vector3(1.9, 0, 0))
	var grip := await _grab(person)
	check(_log.count(&"started") == 2, "slepen is zelf ook verdacht")
	var from := _player.global_position
	Input.action_press("hurry")
	await _walk(&"move_left", func() -> bool: return _player.global_position.x < 0.0, 6.0)
	Input.action_release("hurry")
	check(_player.velocity.length() < _player.speed * 0.62, "langzaam, ook met Shift")
	check(from.distance_to(_player.global_position) > 1.5, "komt vooruit")
	var inside := [false]
	var passed := func() -> bool:
		for bone: String in ["Head", "Hips", "Torso"]:
			var at := person.look.bone_position(bone)
			inside[0] = inside[0] or (absf(at.z + 3.0) < 0.12 and absf(at.x) > 0.75)
		return person.look.bone_position("Head").z < -3.6
	check(await _walk(&"move_up", passed, 12.0), "helemaal door de deur")
	check(not inside[0], "nooit in de muur")
	check(grip.is_dragging(), "nog vast")
	await _hold(0.05)
	check(not grip.is_dragging(), "nog eens E laat los")
	check_equal(_log.count(&"started"), _log.count(&"stopped"), "netjes afgemeld")
	check(person.is_unconscious(), "ligt er nog")
	await steps(30)
	check(PersonActions.of(person).is_lying(), "ligt plat")


func test_muur_houdt_het_lichaam_tegen() -> void:
	_setup(Vector3(0, 0, -3))
	var person := _person(Vector3.ZERO)
	await _grab(person)
	_wall(Vector3(1.2, 1.5, 0.9), Vector3(0.25, 3, 1.4)) # alleen naast het lichaam
	Input.action_press(&"move_right")
	await steps(180)
	Input.action_release(&"move_right")
	check(person.look.bone_position("Head").x < 1.1 or person.look.bone_position("Head").z < 0.2, "hoofd niet door de muur")
	_player.grip.let_go()


func test_getuige_ziet_slepen() -> void:
	_setup(Vector3(0, 0, -3))
	var person := _person(Vector3.ZERO)
	var witness := _witness(Vector3(4, 0, 0), Vector3(20, 0, 0)) # rug ernaartoe
	await _grab(person)
	check(not _log.has(&"alarmed"), "nog niets gezien")
	witness.rotation.y = PI / 2.0
	check(await until(func() -> bool: return _log.has(&"alarmed"), 2.0), "ziet het slepen")


func test_bijkomen_doodgaan_en_verdwijnen_tijdens_slepen() -> void:
	for ending: StringName in [&"wakes", &"player_dies", &"freed", &"caught"]:
		_setup(Vector3(0, 0, -3))
		var person := _person(Vector3.ZERO)
		var grip := await _grab(person)
		await steps(5)
		match ending:
			&"wakes": person.wake()
			&"player_dies": _player.health.take_damage(INF, &"test")
			&"freed": person.free()
			&"caught": Events.player_caught.emit(person)
		await steps(5)
		check(not grip.is_dragging(), "los na " + ending)
		check_equal(grip.get_child_count(), 0, "capsule weg na " + ending)
		check_equal(_log.count(&"started"), _log.count(&"stopped"), "afgemeld na " + ending)
		if ending == &"wakes":
			await steps(150)
			check(absf(person.global_position.y) < 0.05 and not person.look.is_busy(), "staat op")
			check_equal(person.look.action, CharacterLook.Action.IDLE, "gewoon weer mens")
		for child in stage.get_children():
			child.free()


# --- Kast ---

func test_in_de_kast_en_eruit() -> void:
	_setup(Vector3(0, 0, -3))
	var closet: BroomCloset = CLOSET.instantiate()
	closet.position = Vector3(0, 0, -4)
	stage.add_child(closet)
	var person := _person(Vector3.ZERO)
	await _grab(person)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_RELEASE"), "nog te ver van de kast")
	check(await _walk(&"move_up", _prompt_is(Texts.one("ACTION_STASH")), 8.0), "bij de kast")
	await steps(15)
	await _hold(0.8)
	check(closet.occupant == person and person.is_hidden, "zit erin")
	check(not _player.grip.is_dragging(), "handen vrij")
	check(await until(func() -> bool: return not closet.is_moving(), 3.0), "deur dicht")
	check(not person.look.visible, "niet te zien")
	check(closet.occupant.is_unconscious(), "en nog steeds bewusteloos")
	var colleague := _witness(Vector3(2, 0, -2), closet.position)
	await steps(200)
	check(person.is_unconscious() and colleague.controller == null, "niemand vindt hem")
	check(person.controller == person, "het dagritme heeft hem niet")
	colleague.queue_free()

	var second := _person(Vector3(0, 0, 0))
	await _down(second)
	_player.grip.take(second)
	check(not closet.get_node("Stash").can_be_done_by(_player), "één per kast")
	_player.grip.let_go()
	check(closet.get_node("Stash").can_be_done_by(_player), "wel eruit halen")
	closet._thump()
	check(closet.take_out() == person, "ook midden in het gebonk")
	await steps(60)
	check(not person.is_hidden and person.look.visible and person.is_unconscious(), "ligt weer buiten")
	check(PersonActions.of(person).is_lying(), "languit")
	check(absf(person.look.bone_position("Head").z - person.global_position.z) < 0.1, "evenwijdig aan de kast")


func test_een_dode_mag_ook() -> void:
	_setup(Vector3(0, 0, -3))
	var closet: BroomCloset = CLOSET.instantiate()
	closet.position = Vector3(0, 0, -4)
	stage.add_child(closet)
	var person := _person(Vector3.ZERO)
	person.health.take_damage(INF, PencilReview.CAUSE)
	await until(func() -> bool: return PersonActions.of(person).is_lying(), 4.0)
	check(closet.put_in(person), "past")
	_witness(Vector3(2, 0, -2), closet.position)
	await steps(120)
	check(not _log.has(&"alarmed"), "in de kast vindt niemand hem")


# --- Op de verdieping ---

func test_verdieping_kasten_dagritme_en_stoel() -> void:
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	stage.add_child(level)
	check(await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() >= 12, 10.0), "personeel")
	_player = level.get_node("Floor/Player")
	var closets := get_tree().get_nodes_in_group("broom_closets")
	check_equal(closets.size(), 2, "twee kasten")
	await steps(60)
	var map := _player.get_world_3d().navigation_map
	for closet: BroomCloset in closets:
		var front: Vector3 = closet.global_transform * Vector3(0, 0, 0.95)
		var nearest := NavigationServer3D.map_get_closest_point(map, front)
		check(Reach.flat_distance(nearest, front) < 0.4, "voor de kast kun je staan")

	var person := get_tree().get_first_node_in_group("staff") as Person
	PersonActions.attach_to(person)
	person.stand_up()
	person.knock_out(75.0)
	(closets[0] as BroomCloset).put_in(person)
	await steps(120)
	check(not Routine.of(person).can_chat(), "geen praatje met wie in de kast zit")
	check(not Routine.of(person).invite(_player.global_position, 0.0), "niet op de taart")
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		check(spot.occupant != person, "houdt geen plek bezet")

	var sabotage: Sabotage = get_tree().get_nodes_in_group("workstations")[0].get_node("ChairAccident/Sabotage")
	check(not sabotage.can_be_done_by(_player), "stoel niet zonder sleutel")
	Items.of(_player).add(&"wrench")
	Items.of(_player).add(&"gas_spring")
	check(not sabotage.can_be_done_by(_player), "stoel niet met collega's erbij")
	check_equal(sabotage.blocked_reason(_player), Texts.one("BLOCKED_COLLEAGUES"), "en dat staat erbij")
