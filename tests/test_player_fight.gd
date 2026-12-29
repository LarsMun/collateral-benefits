extends TestCase
## Fighting by the player: stabbing, throwing, blocking, dodging and taking blows.

const PLAYER := preload("res://player/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")
const HUD := preload("res://ui/office_hud.tscn")
const KEYS: Array[StringName] = [&"attack", &"block", &"dodge", &"interact", &"move_left", &"move_right", &"move_up", &"move_down"]

var _player: Consultant
var _log: Array[StringName] = []
## Something the player can hit, at a fixed spot.
var _dummy: Node3D


func _ready() -> void:
	Events.sabotage_started.connect(func(s: Sabotage, _a: Node3D) -> void: _log.append(&"started" if s is Assault else &"other"))
	Events.sabotage_performed.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"performed"))
	Events.sabotage_stopped.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"stopped"))


## The player stands in the middle and faces -Z.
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


## Faces -Z (back to the player), or with PI toward him.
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


## A real input event, so it also passes the menus.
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


## A blow pushing toward +Z comes from the front, toward -Z from behind.
func _blow(toward := Vector3.BACK, kind: StringName = &"fist", heavy: bool = false) -> Blow:
	var blow := Blow.make(_dummy, kind, _player.global_position + Vector3.UP, toward)
	blow.is_heavy = heavy
	return blow


## From the viewport to the window.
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


# --- Stabbing ---

func test_two_stabs_from_the_front() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -1.0), PI)
	await _stab()
	check(not person.health.is_dead, "one stab from the front is not enough")
	check(person.health.current < 60.0, "but it does hurt")
	await _stab()
	check(person.health.is_dead, "two stabs are")
	check_equal(person.health.last_cause, &"pencil", "with the pencil")
	check_equal(_player.fight.pencils, 3, "the pencil stays")


func test_one_stab_from_behind() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -1.0))
	await _stab()
	check(person.health.is_dead, "dead at once")


func test_reach_angle_and_wall() -> void:
	await _setup()
	var far := _person(Vector3(0, 0, -2.1))
	await _stab()
	check(not far.health.is_dead, "too far away")
	far.queue_free()
	_player.global_position = Vector3.ZERO
	var beside := _person(Vector3(1.0, 0, 0))
	await _stab()
	check(not beside.health.is_dead, "not to the side")
	beside.queue_free()
	_player.global_position = Vector3.ZERO
	var angled := _person(Vector3(0.4, 0, -1.0))
	await _stab()
	check(angled.health.is_dead, "diagonally in front: he pulls toward it by himself")
	angled.queue_free()
	_player.global_position = Vector3.ZERO
	_player.rotation.y = 0.0
	_wall(Vector3(0, 0.65, -0.6), Vector3(3, 1.3, 0.1))
	var behind := _person(Vector3(0, 0, -1.1))
	await _stab()
	check(not behind.health.is_dead, "not through a wall")


func test_without_pencil_the_clipboard() -> void:
	await _setup()
	_player.fight.pencils = 0
	var person := _person(Vector3(0, 0, -1.0), PI)
	await _tap(&"attack")
	check_equal(_player.fight.tool, &"clipboard", "hits with the clipboard")
	await steps(60)
	check(not person.health.is_dead and person.health.current < 100.0, "less damage")
	await _throw()
	check_equal(stage.get_tree().get_nodes_in_group("thrown_pencils").size(), 0, "nothing to throw")


func test_swings_vary() -> void:
	await _setup()
	var seen: Dictionary[StringName, bool] = {}
	for i in 30:
		seen[_player.fight._pick(FightClips.STABS)] = true
	check(seen.size() >= 3, "at least three variants")


func test_witnesses_and_sabotage() -> void:
	await _setup()
	var sabotage := Sabotage.new()
	sabotage.label = "ACTION_SABOTAGE"
	sabotage.work_time = 5.0
	sabotage.position = Vector3(0, 0, -0.8)
	stage.add_child(sabotage)
	Input.action_press("interact")
	await steps(10)
	check(_player.pencil.is_working(), "working")
	_log.clear()
	await _stab()
	Input.action_release("interact")
	check(not _player.pencil.is_working(), "attacking interrupts the work")
	await steps(40)
	check_equal(_log, [&"stopped", &"started", &"performed", &"stopped"] as Array[StringName], "witnesses hear it in the right order")


func test_watcher_sees_it_at_once() -> void:
	await _setup()
	var watcher_person := _person(Vector3(0, 0, -4), PI)
	var witness := Watcher.attach_to(watcher_person) as Witness
	await steps(3)
	await _tap(&"attack")
	await steps(20)
	check(witness.state != Witness.State.WATCHING, "sees the swing at once")


func test_not_while_dragging() -> void:
	await _setup()
	var body := _person(Vector3(0, 0, -0.6))
	PersonActions.attach_to(body)
	body.knock_out(60.0)
	await steps(120)
	_player.grip.take(body)
	await steps(3)
	await _tap(&"attack")
	check(not _player.fight.is_busy(), "no free hands")
	check(_player.grip.is_dragging(), "keeps dragging")


# --- Throwing ---

func test_throw_at_someone_unaware() -> void:
	await _setup()
	var person := _person(Vector3(0.3, 0, -6.0))
	await _throw()
	check(person.health.is_dead, "in one go")
	check_equal(person.health.last_cause, &"thrown", "by the throw")
	check_equal(_player.fight.pencils, 2, "one pencil fewer")


func test_throw_at_someone_who_sees_him() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -5.0), PI)
	await _throw()
	check(person.health.is_dead, "also from the front in one go")


func test_throw_sticks_in_low_wall() -> void:
	await _setup()
	_wall(Vector3(0, 0.65, -4.0), Vector3(6, 1.3, 0.2))
	var person := _person(Vector3(0, 0, -5.0))
	for i in 4:
		await _throw()
	var pencils := get_tree().get_nodes_in_group("thrown_pencils")
	check_equal(pencils.size(), 3, "three pencils, he has no more")
	for pencil: ThrownPencil in pencils:
		check(not pencil.is_flying and absf(pencil.global_position.z + 3.85) < 0.2, "stuck in the wall: %s" % pencil.global_position)
	check(not person.health.is_dead, "not over the wall")


func test_throw_has_a_limit() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, -16.0))
	await _throw()
	await steps(60)
	check_equal(person.health.current, 100.0, "too far")


# --- Blocking ---

func test_block_from_front_not_from_behind() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	check_equal(_player.receive_blow(_blow()), Blow.Result.BLOCKED, "from the front")
	check_equal(_player.receive_blow(_blow(Vector3(1, 0, 1))), Blow.Result.BLOCKED, "diagonally from the front")
	check_equal(_player.health.current, 100.0, "no damage")
	check_equal(_player.receive_blow(_blow(Vector3.FORWARD)), Blow.Result.HIT, "from behind")
	check_equal(_player.health.current, 66.0, "damage this time")
	_send(&"block", false)


func test_heavy_breaks_through() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	check_equal(_player.receive_blow(_blow(Vector3.BACK, &"baton", true)), Blow.Result.HIT, "through")
	check_equal(_player.health.current, 83.0, "half damage")
	check_equal(_player.fight.state, Fight.State.STAGGER, "staggers")
	_send(&"block", false)


func test_arm_gets_tired() -> void:
	await _setup()
	_send(&"block", true)
	await steps(20)
	for i in 5:
		check_equal(_player.receive_blow(_blow()), Blow.Result.BLOCKED, "blow %d" % i)
	await steps(3)
	check_equal(_player.receive_blow(_blow()), Blow.Result.HIT, "then his arm drops")
	await steps(110)
	check_equal(_player.fight.state, Fight.State.BLOCK, "and comes back up")
	_send(&"block", false)


func test_bounce_back() -> void:
	await _setup()
	var thrower := _person(Vector3(0, 0, -4.0), PI)
	await steps(3)
	_send(&"block", true)
	await steps(4)
	var blow := _blow(Vector3.BACK, &"thrown")
	blow.source = thrower
	check_equal(_player.receive_blow(blow), Blow.Result.BLOCKED, "caught")
	check_equal(blow.source, _player, "the player has it now")
	await steps(40)
	check(thrower.health.current < 100.0, "back to the sender")
	blow = _blow(Vector3.BACK, &"thrown")
	blow.source = thrower
	_player.receive_blow(blow)
	check_equal(blow.source, thrower, "too late: only caught")
	_send(&"block", false)


# --- Dodging ---

func test_dodge() -> void:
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
	check_equal(_player.receive_blow(_blow()), Blow.Result.DODGED, "untouchable")
	await steps(12)
	check_equal(_player.receive_blow(_blow()), Blow.Result.HIT, "no longer at the end")
	_send(&"dodge", false)
	Input.action_release("move_up")
	await steps(60)
	var before := _player.global_position
	check(from.distance_to(before) > 1.5, "really away")
	await steps(50)
	Input.action_press("move_right")
	check(_player.fight.dodge(), "again")
	Input.action_release("move_right")
	await steps(24)
	check(not _player.fight.dodge(), "cool down first")
	check(_player.global_position.x < 0.85, "not through the wall")
	check(_player.look.transform.is_equal_approx(Transform3D.IDENTITY), "upright again")


func test_dodge_distance() -> void:
	await _setup()
	_player.fight.dodge()
	await steps(21)
	var distance := _player.global_position.length()
	check(distance > 1.9 and distance < 2.5, "about 2.2 m: %.2f" % distance)


# --- Blows ---

func test_three_blows() -> void:
	await _setup()
	_player.receive_blow(_blow())
	check_equal(_player.receive_blow(_blow()), Blow.Result.IGNORED, "briefly invulnerable")
	await steps(40)
	_player.receive_blow(_blow())
	check(_player.fitness.is_on_last(), "one blow left")
	await steps(40)
	check(not _player.health.is_dead, "still alive")
	_player.receive_blow(_blow())
	check(_player.health.is_dead, "three is enough")
	check_equal(_player.receive_blow(_blow()), Blow.Result.IGNORED, "and then it is over")


func test_heal_until_the_next_blow() -> void:
	await _setup()
	_player.receive_blow(_blow())
	await steps(40)
	_player.receive_blow(_blow())
	await steps(11 * 60)
	check_equal(_player.health.current, 32.0, "not rested enough yet")
	await steps(9 * 60)
	check_equal(_player.health.current, 66.0, "one back, no more")
	check(stage.get_tree().get_nodes_in_group("stains").size() > 0, "left a trace")


# --- Mouse ---

func test_aim_with_the_mouse() -> void:
	await _setup()
	var camera := _camera()
	await steps(2)
	for target: Vector3 in [Vector3(3, 0, 0), Vector3(-2, 0, 2)]:
		_point_at(camera.unproject_position(target))
		await steps(2)
		check(_player.fight.aim.point().distance_to(target) < 0.05, "points at %s" % target)
	camera.h_offset = 2.5 # as with an open clipboard
	_point_at(camera.unproject_position(Vector3(3, 0, 0)))
	await steps(2)
	check(_player.fight.aim.point().distance_to(Vector3(3, 0, 0)) < 0.05, "also when the view is shifted sideways")
	check(_player.global_basis.z.z > 0.99, "still faces where he walked")
	var person := _person(Vector3(1.0, 0, 0))
	await steps(2)
	_point_at(camera.unproject_position(Vector3(1.0, 1.6, 0)))
	await _stab()
	check(person.health.current < 100.0, "pointing at a head is enough")
	check(-_player.global_basis.z.x > 0.9, "and then he turns that way")


func test_click_on_clipboard_does_not_attack() -> void:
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
	check(_log.is_empty() and not _player.fight.is_busy(), "the clipboard catches the click")
	check_equal(clipboard.tab, Clipboard.Tab.MAP, "and uses it")
	await _click(Vector2(30, 400))
	check(_log.has(&"started"), "next to it an attack")


func test_card_only_when_needed() -> void:
	await _setup()
	var hud := HUD.instantiate()
	stage.add_child(hud)
	await steps(30)
	var card := hud.get_node("Fitness")
	check_equal(card.shown, 0.0, "calm: nothing")
	_player.receive_blow(_blow())
	await steps(30)
	check_equal(card.shown, 1.0, "after a blow it is")


# --- Guards and loose items ---

func _guard(at: Vector3, angle: float) -> Person:
	var guard := _person(at, angle)
	guard.profile.role = Roles.GUARD
	guard.take_strength_of(Roles.GUARD)
	Watcher.attach_to(guard)
	return guard


func _hold(kind: ThrownItem.Kind) -> ThrownItem:
	var item := ThrownItem.make(stage, kind, Vector3(0.5, 0.1, 0))
	_player.fight.take_weapon(item)
	return item


func test_guard_from_behind_in_one_stab() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -1.0), 0.0)
	await steps(2)
	check_equal(guard.health.current, Roles.GUARD.max_health, "tougher than the rest")
	await _stab()
	check(guard.health.is_dead, "still in one go")


func test_guard_from_the_front_not() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -1.0), PI)
	await steps(2)
	await _stab()
	check(not guard.health.is_dead, "he sees it coming")


func test_throw_also_kills_a_guard() -> void:
	await _setup()
	var guard := _guard(Vector3(0, 0, -5.0), PI)
	await steps(2)
	await _throw()
	check(guard.health.is_dead, "from the front")


func test_pick_up_hit_and_break() -> void:
	await _setup()
	var item := ThrownItem.make(stage, ThrownItem.Kind.MUG, Vector3(0.3, 0.1, -0.4))
	await steps(20)
	_send(&"interact", true)
	await steps(20)
	_send(&"interact", false)
	check_equal(_player.fight.weapon, item, "mug in hand")
	check(_log.count(&"performed") == 0, "no sabotage")
	var person := _person(Vector3(0, 0, -1.0), PI)
	await steps(2)
	await _stab()
	check(not person.health.is_dead and person.health.current < 60.0, "a hefty blow")
	check(_player.fight.weapon == null, "the mug is broken")
	await _stab()
	check_equal(_player.fight.tool, &"pencil", "the pencil again")


func _clear() -> void:
	for child in stage.get_children():
		child.free()


func test_every_item_from_behind_and_thrown() -> void:
	for kind: ThrownItem.Kind in Weapon.STATS:
		var id: StringName = Weapon.STATS[kind][0]
		_clear()
		await _setup()
		_hold(kind)
		var person := _person(Vector3(0, 0, -1.0))
		await steps(2)
		await _stab()
		check(person.health.is_dead, "%s from behind" % id)
		check_equal(person.health.last_cause, id, "cause")
		_clear()
		await _setup()
		var item := _hold(kind)
		person = _person(Vector3(0, 0, -5.0), PI)
		await steps(2)
		await _throw()
		await steps(60)
		check_equal(person.health.is_dead, Weapon.is_blade(item) if is_instance_valid(item) else id in Weapon.BLADES, "%s thrown" % id)
		check(person.health.current < 60.0, "%s hits" % id)
		check(_player.fight.weapon == null and _player.fight.pencils == 3, "%s is gone, pencils are not" % id)


func test_taking_another_item_drops_the_first() -> void:
	await _setup()
	var first := _hold(ThrownItem.Kind.STAPLER)
	var second := _hold(ThrownItem.Kind.SCISSORS)
	check(first.holder == null and second.holder == _player and _player.fight.weapon == second, "swapped")
