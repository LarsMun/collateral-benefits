extends TestCase
## Vechten door de speler: steken, gooien, afweren, wegduiken en klappen krijgen.

const PLAYER := preload("res://people/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")
const HUD := preload("res://ui/office_hud.tscn")
const KEYS: Array[StringName] = [&"attack", &"block", &"dodge", &"interact", &"move_left", &"move_right", &"move_up", &"move_down"]

var _player: Consultant
var _log: Array[StringName] = []
## Iets wat de speler kan raken, op een vaste plek.
var _dummy: Node3D


func _ready() -> void:
	Events.sabotage_started.connect(func(s: Sabotage, _a: Node3D) -> void: _log.append(&"started" if s is Assault else &"other"))
	Events.sabotage_performed.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"performed"))
	Events.sabotage_stopped.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"stopped"))


## De speler staat in het midden en kijkt naar -Z.
func _setup() -> void:
	for key in KEYS:
		Input.action_release(key)
	_log.clear()
	add_floor(60.0)
	_player = PLAYER.instantiate()
	stage.add_child(_player)
	_dummy = Node3D.new()
	_dummy.position = Vector3(0, 0, -4)
	stage.add_child(_dummy)
	await steps(3)


## Kijkt naar -Z (met de rug naar de speler), of met PI naar hem toe.
func _person(at: Vector3, angle: float = 0.0) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.rotation.y = angle
	person.profile = StaffProfile.new()
	stage.add_child(person)
	person.add_to_group("staff")
	return person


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


## Een echte invoergebeurtenis, zodat hij ook langs de menu's komt.
func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(action: StringName) -> void:
	_send(action, true)
	await steps(2)
	_send(action, false)
	await steps(2)


func _stab() -> void:
	await _tap(&"attack")
	await steps(40)


func _throw() -> void:
	_send(&"attack", true)
	await steps(24)
	_send(&"attack", false)
	await steps(50)


## Een klap die naar +Z duwt komt van voren, naar -Z van achteren.
func _blow(toward := Vector3.BACK, kind: StringName = &"fist", heavy: bool = false) -> Blow:
	var blow := Blow.make(_dummy, kind, _player.global_position + Vector3.UP, toward)
	blow.is_heavy = heavy
	return blow


## Van het beeld naar het venster.
func _to_window(at: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * at


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = _to_window(at)
		event.global_position = _to_window(at)
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await steps(2)


func _camera() -> Camera3D:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	camera.position = Vector3(10, 10, 10)
	stage.add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	return camera


func _point_at(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _to_window(at)
	event.global_position = _to_window(at)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# --- Steken ---

func test_twee_steken_van_voren() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -1.0), PI)
	await _stab()
	check(not person.health.is_dead, "één steek van voren is niet genoeg")
	check(person.health.current < 60.0, "maar doet wel pijn")
	await _stab()
	check(person.health.is_dead, "twee steken wel")
	check_equal(person.health.last_cause, &"pencil", "met het potlood")
	check_equal(_player.fight.pencils, 3, "het potlood blijft")


func test_een_steek_van_achteren() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -1.0))
	await _stab()
	check(person.health.is_dead, "meteen dood")


func test_bereik_hoek_en_muur() -> void:
	await _setup()
	var far := _person(Vector3(0, 0, -2.1))
	await _stab()
	check(not far.health.is_dead, "te ver weg")
	far.queue_free()
	_player.global_position = Vector3.ZERO
	var beside := _person(Vector3(1.0, 0, 0))
	await _stab()
	check(not beside.health.is_dead, "niet opzij")
	beside.queue_free()
	_player.global_position = Vector3.ZERO
	var angled := _person(Vector3(0.4, 0, -1.0))
	await _stab()
	check(angled.health.is_dead, "schuin voor hem: hij trekt er vanzelf naartoe")
	angled.queue_free()
	_player.global_position = Vector3.ZERO
	_player.rotation.y = 0.0
	_wall(Vector3(0, 0.65, -0.6), Vector3(3, 1.3, 0.1))
	var behind := _person(Vector3(0, 0, -1.1))
	await _stab()
	check(not behind.health.is_dead, "niet door een muur")


func test_zonder_potlood_het_klembord() -> void:
	await _setup()
	_player.fight.pencils = 0
	var person := _person(Vector3(0, 0, -1.0), PI)
	await _tap(&"attack")
	check_equal(_player.fight.tool, &"clipboard", "slaat met het klembord")
	await steps(60)
	check(not person.health.is_dead and person.health.current < 100.0, "minder schade")
	await _throw()
	check_equal(stage.get_tree().get_nodes_in_group("thrown_pencils").size(), 0, "niets om te gooien")


func test_uithalen_wisselen() -> void:
	await _setup()
	var seen: Dictionary[StringName, bool] = {}
	for i in 30:
		seen[_player.fight._pick(FightClips.STABS)] = true
	check(seen.size() >= 3, "minstens drie varianten")


func test_getuigen_en_saboteren() -> void:
	await _setup()
	var sabotage := Sabotage.new()
	sabotage.label = "ACTION_SABOTAGE"
	sabotage.work_time = 5.0
	sabotage.position = Vector3(0, 0, -0.8)
	stage.add_child(sabotage)
	Input.action_press("interact")
	await steps(10)
	check(_player.pencil.is_working(), "bezig")
	_log.clear()
	await _stab()
	Input.action_release("interact")
	check(not _player.pencil.is_working(), "aanvallen breekt het werk af")
	await steps(40)
	check_equal(_log, [&"stopped", &"started", &"performed", &"stopped"] as Array[StringName], "getuigen horen het in de goede volgorde")


func test_kijker_ziet_het_meteen() -> void:
	await _setup()
	var watcher_person := _person(Vector3(0, 0, -4), PI)
	var witness := Watcher.attach_to(watcher_person) as Witness
	await steps(3)
	await _tap(&"attack")
	await steps(20)
	check(witness.state != Witness.State.WATCHING, "ziet de uithaal meteen")


func test_niet_tijdens_slepen() -> void:
	await _setup()
	var body := _person(Vector3(0, 0, -0.6))
	PersonActions.attach_to(body)
	body.knock_out(60.0)
	await steps(120)
	_player.grip.take(body)
	await steps(3)
	await _tap(&"attack")
	check(not _player.fight.is_busy(), "geen handen vrij")
	check(_player.grip.is_dragging(), "sleept door")


# --- Gooien ---

func test_worp_op_wie_niets_doorheeft() -> void:
	await _setup()
	var person := _person(Vector3(0.3, 0, -6.0))
	await _throw()
	check(person.health.is_dead, "in één keer")
	check_equal(person.health.last_cause, &"thrown", "door de worp")
	check_equal(_player.fight.pencils, 2, "één potlood minder")


func test_worp_op_wie_hem_ziet() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -5.0), PI)
	await _throw()
	check(person.health.is_dead, "ook van voren in één keer")


func test_worp_blijft_in_lage_muur_steken() -> void:
	await _setup()
	_wall(Vector3(0, 0.65, -4.0), Vector3(6, 1.3, 0.2))
	var person := _person(Vector3(0, 0, -5.0))
	for i in 4:
		await _throw()
	var pencils := get_tree().get_nodes_in_group("thrown_pencils")
	check_equal(pencils.size(), 3, "drie potloden, meer heeft hij niet")
	for pencil: ThrownPencil in pencils:
		check(not pencil.is_flying and absf(pencil.global_position.z + 3.85) < 0.2, "zit in de muur: %s" % pencil.global_position)
	check(not person.health.is_dead, "niet over de muur heen")


func test_worp_heeft_een_grens() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -16.0))
	await _throw()
	await steps(60)
	check_equal(person.health.current, 100.0, "te ver")


# --- Afweren ---

func test_afweren_van_voren_niet_van_achteren() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	check_equal(_player.receive_blow(_blow()), Blow.Result.BLOCKED, "van voren")
	check_equal(_player.receive_blow(_blow(Vector3(1, 0, 1))), Blow.Result.BLOCKED, "schuin van voren")
	check_equal(_player.health.current, 100.0, "geen schade")
	check_equal(_player.receive_blow(_blow(Vector3.FORWARD)), Blow.Result.HIT, "van achteren")
	check_equal(_player.health.current, 66.0, "wel schade")
	_send(&"block", false)


func test_zwaar_breekt_erdoor() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	check_equal(_player.receive_blow(_blow(Vector3.BACK, &"baton", true)), Blow.Result.HIT, "erdoor")
	check_equal(_player.health.current, 83.0, "halve schade")
	check_equal(_player.fight.state, Fight.State.STAGGER, "struikelt")
	_send(&"block", false)


func test_arm_wordt_moe() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	for i in 5:
		check_equal(_player.receive_blow(_blow()), Blow.Result.BLOCKED, "klap %d" % i)
	await steps(3)
	check_equal(_player.receive_blow(_blow()), Blow.Result.HIT, "dan zakt zijn arm")
	await steps(110)
	check_equal(_player.fight.state, Fight.State.BLOCK, "en komt hij weer omhoog")
	_send(&"block", false)


func test_terugkaatsen() -> void:
	await _setup()
	var thrower := _person(Vector3(0, 0, -4.0), PI)
	await steps(3)
	_send(&"block", true)
	await steps(4)
	var blow := _blow(Vector3.BACK, &"thrown")
	blow.source = thrower
	check_equal(_player.receive_blow(blow), Blow.Result.BLOCKED, "opgevangen")
	check_equal(blow.source, _player, "de speler heeft hem nu")
	await steps(40)
	check(thrower.health.current < 100.0, "terug bij de afzender")
	blow = _blow(Vector3.BACK, &"thrown")
	blow.source = thrower
	_player.receive_blow(blow)
	check_equal(blow.source, thrower, "te laat: alleen opgevangen")
	_send(&"block", false)


# --- Wegduiken ---

func test_wegduiken() -> void:
	await _setup()
	_wall(Vector3(1.2, 0.65, 0), Vector3(0.2, 1.3, 4))
	Input.action_press("move_left")
	await steps(2)
	Input.action_release("move_left")
	Input.action_press("move_up")
	await steps(1)
	var from := _player.global_position
	_send(&"dodge", true)
	await steps(5)
	check_equal(_player.receive_blow(_blow()), Blow.Result.DODGED, "onraakbaar")
	await steps(12)
	check_equal(_player.receive_blow(_blow()), Blow.Result.HIT, "aan het eind niet meer")
	_send(&"dodge", false)
	Input.action_release("move_up")
	await steps(60)
	var before := _player.global_position
	check(from.distance_to(before) > 1.5, "echt weg")
	await steps(50)
	Input.action_press("move_right")
	check(_player.fight.dodge(), "opnieuw")
	Input.action_release("move_right")
	await steps(24)
	check(not _player.fight.dodge(), "eerst afkoelen")
	check(_player.global_position.x < 0.85, "niet door de muur")
	check(_player.look.transform.is_equal_approx(Transform3D.IDENTITY), "weer rechtop")


func test_duik_afstand() -> void:
	await _setup()
	_player.fight.dodge()
	await steps(21)
	var distance := _player.global_position.length()
	check(distance > 1.9 and distance < 2.5, "ongeveer 2,2 m: %.2f" % distance)


# --- Klappen ---

func test_drie_klappen() -> void:
	await _setup()
	_player.receive_blow(_blow())
	check_equal(_player.receive_blow(_blow()), Blow.Result.IGNORED, "even onkwetsbaar")
	await steps(40)
	_player.receive_blow(_blow())
	check(_player.fitness.is_on_last(), "nog één klap")
	await steps(40)
	check(not _player.health.is_dead, "leeft nog")
	_player.receive_blow(_blow())
	check(_player.health.is_dead, "drie is genoeg")
	check_equal(_player.receive_blow(_blow()), Blow.Result.IGNORED, "en dan is het klaar")


func test_genezen_tot_de_volgende_klap() -> void:
	await _setup()
	_player.receive_blow(_blow())
	await steps(40)
	_player.receive_blow(_blow())
	await steps(11 * 60)
	check_equal(_player.health.current, 32.0, "nog geen rust genoeg")
	await steps(9 * 60)
	check_equal(_player.health.current, 66.0, "eentje terug, niet meer")
	check(stage.get_tree().get_nodes_in_group("stains").size() > 0, "liet een spoor na")


# --- Muis ---

func test_richten_met_de_muis() -> void:
	await _setup()
	var camera := _camera()
	await steps(2)
	for target: Vector3 in [Vector3(3, 0, 0), Vector3(-2, 0, 2)]:
		_point_at(camera.unproject_position(target))
		await steps(2)
		check(_player.fight.aim.point().distance_to(target) < 0.05, "wijst naar %s" % target)
	camera.h_offset = 2.5 # zoals met een open klembord
	_point_at(camera.unproject_position(Vector3(3, 0, 0)))
	await steps(2)
	check(_player.fight.aim.point().distance_to(Vector3(3, 0, 0)) < 0.05, "ook als het beeld opzij is geschoven")
	check(_player.global_basis.z.z > 0.99, "kijkt nog waar hij liep")
	var person := _person(Vector3(1.0, 0, 0))
	await steps(2)
	_point_at(camera.unproject_position(Vector3(1.0, 1.6, 0)))
	await _stab()
	check(person.health.current < 100.0, "wijzen naar een hoofd is genoeg")
	check(-_player.global_basis.z.x > 0.9, "en dan draait hij die kant op")


func test_klik_op_klembord_valt_niet_aan() -> void:
	await _setup()
	stage.add_child(HUD.instantiate())
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	stage.add_child(clipboard)
	clipboard.open()
	await steps(30)
	_log.clear()
	var board := (clipboard.get_node("Board") as Control).get_global_rect()
	await _click(board.get_center())
	await _click((clipboard.get_node("Board/Tabs/Map") as Control).get_global_rect().get_center())
	check(_log.is_empty() and not _player.fight.is_busy(), "het klembord vangt de klik")
	check_equal(clipboard.tab, Clipboard.Tab.MAP, "en gebruikt hem")
	await _click(Vector2(30, 400))
	check(_log.has(&"started"), "ernaast wel een aanval")


func test_kaartje_alleen_als_het_nodig_is() -> void:
	await _setup()
	var hud := HUD.instantiate()
	stage.add_child(hud)
	await steps(30)
	var card := hud.get_node("Fitness")
	check_equal(card.shown, 0.0, "rustig: niets")
	_player.receive_blow(_blow())
	await steps(30)
	check_equal(card.shown, 1.0, "na een klap wel")


# --- Bewakers en losse voorwerpen ---

func _guard(at: Vector3, angle: float) -> Person:
	var guard := _person(at, angle)
	guard.profile.job = StaffProfile.Job.GUARD
	Watcher.attach_to(guard)
	return guard


func _hold(kind: ThrownItem.Kind) -> ThrownItem:
	var item := ThrownItem.make(stage, kind, Vector3(0.5, 0.1, 0))
	_player.fight.take_weapon(item)
	return item


func test_bewaker_van_achteren_in_een_steek() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -1.0), 0.0)
	await steps(2)
	check_equal(guard.health.current, GuardDuty.HEALTH, "taaier dan de rest")
	await _stab()
	check(guard.health.is_dead, "toch in één keer")


func test_bewaker_van_voren_niet() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -1.0), PI)
	await steps(2)
	await _stab()
	check(not guard.health.is_dead, "die ziet het aankomen")


func test_worp_doodt_ook_een_bewaker() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -5.0), PI)
	await steps(2)
	await _throw()
	check(guard.health.is_dead, "van voren")


func test_oppakken_slaan_en_kapot() -> void:
	await _setup()
	var item := ThrownItem.make(stage, ThrownItem.Kind.MUG, Vector3(0.3, 0.1, -0.4))
	await steps(20)
	_send(&"interact", true)
	await steps(20)
	_send(&"interact", false)
	check_equal(_player.fight.weapon, item, "mok in de hand")
	check(_log.count(&"performed") == 0, "geen sabotage")
	var person := _person(Vector3(0, 0, -1.0), PI)
	await steps(2)
	await _stab()
	check(not person.health.is_dead and person.health.current < 60.0, "een flinke klap")
	check(_player.fight.weapon == null, "de mok is stuk")
	await _stab()
	check_equal(_player.fight.tool, &"pencil", "weer het potlood")


func _clear() -> void:
	for child in stage.get_children():
		child.free()


func test_elk_voorwerp_van_achteren_en_gegooid() -> void:
	for kind: ThrownItem.Kind in Weapon.STATS:
		var id: StringName = Weapon.STATS[kind][0]
		_clear()
		await _setup()
		_hold(kind)
		var person := _person(Vector3(0, 0, -1.0))
		await steps(2)
		await _stab()
		check(person.health.is_dead, "%s van achteren" % id)
		check_equal(person.health.last_cause, id, "oorzaak")
		_clear()
		await _setup()
		var item := _hold(kind)
		person = _person(Vector3(0, 0, -5.0), PI)
		await steps(2)
		await _throw()
		await steps(60)
		check_equal(person.health.is_dead, Weapon.is_blade(item) if is_instance_valid(item) else id in Weapon.BLADES, "%s gegooid" % id)
		check(person.health.current < 60.0, "%s raakt" % id)
		check(_player.fight.weapon == null and _player.fight.pencils == 3, "%s is weg, potloden niet" % id)


func test_ander_voorwerp_pakken_laat_het_eerste_vallen() -> void:
	await _setup()
	var first := _hold(ThrownItem.Kind.STAPLER)
	var second := _hold(ThrownItem.Kind.SCISSORS)
	check(first.holder == null and second.holder == _player and _player.fight.weapon == second, "gewisseld")
