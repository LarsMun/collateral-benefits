extends TestCase
## Pencil, reassuring and calling out.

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
	var parent := Node3D.new() # just like in the levels: the group is on the parent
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


func test_holding_performs() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	check_equal(player.pencil.prompt, "gasveer losdraaien", "prompt")
	Input.action_press("interact")
	await steps(15)
	check(player.pencil.is_working() and not sabotage.is_done, "is bezig")
	check(player.pencil.progress > 0.2 and player.pencil.progress < 0.8, "ring runs")
	check_equal(player.look.action, CharacterLook.Action.INTERACT, "beweging")
	await steps(30)
	check(sabotage.is_done, "uitgevoerd")
	check(-player.global_basis.z.x > 0.9, "looks at the object")
	check_equal([_started, _stopped], [1, 1], "start and end")
	await steps(10)
	check_equal(player.pencil.prompt, "", "prompt gone")
	check(player.look.action != CharacterLook.Action.INTERACT, "movement stops")
	_release_all()


func test_holding_does_not_start_the_next() -> void:
	_player()
	_sabotage(Vector3(0.8, 0.5, 0.0), 0.2)
	var second := _sabotage(Vector3(-1.0, 0.5, 0.0), 0.2)
	await steps(4)
	Input.action_press("interact")
	await steps(60)
	check(not second.is_done, "second waits for a new press")
	check_equal(_started, 1, "started once")
	_release_all()


func test_loslaten_breekt_af() -> void:
	_player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	Input.action_release("interact")
	await steps(60)
	check(not sabotage.is_done, "not performed")
	check_equal([_started, _stopped], [1, 1], "start and end")


func test_weglopen_breekt_af() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	var before := player.global_position
	check(before.length() < 0.05, "stands still during the work")
	Input.action_press("move_left")
	await steps(5)
	check(not player.pencil.is_working(), "bewegen breekt af")
	Input.action_release("move_left")
	await steps(60)
	check(not sabotage.is_done, "not performed")
	check_equal([_started, _stopped], [1, 1], "start and end")
	_release_all()


func test_being_carried_off_aborts() -> void:
	var player := _player()
	_sabotage(Vector3(1.0, 0.5, 0.0), 2.0)
	await steps(4)
	Input.action_press("interact")
	await steps(5)
	player.global_position = Vector3(-3, 0, 0)
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "start and end")
	_release_all()


func test_doodgaan_breekt_af() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	player.health.take_damage(INF, &"test")
	await steps(60)
	check(not sabotage.is_done, "not performed")
	check_equal([_started, _stopped], [1, 1], "start and end")
	check_equal(player.look.action, CharacterLook.Action.DEAD, "lies")
	_release_all()


func test_dying_by_own_work_reports_once() -> void:
	var player := _player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0), 0.1)
	sabotage.performed.connect(func() -> void: player.health.take_damage(INF, &"test"))
	await steps(4)
	Input.action_press("interact")
	await steps(20)
	check_equal([_started, _stopped], [1, 1], "start and end")
	_release_all()


func test_opgepakt_breekt_af() -> void:
	var player := _player()
	_sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	Events.player_caught.emit(null)
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "start and end")
	Input.action_press("move_left")
	await steps(20)
	check(player.global_position.length() < 0.1, "no longer walks")
	_release_all()


func test_verdwenen_voorwerp_breekt_af() -> void:
	_player()
	var sabotage := _sabotage(Vector3(1.0, 0.5, 0.0))
	await steps(4)
	Input.action_press("interact")
	await steps(12)
	sabotage.queue_free()
	await steps(5)
	check_equal([_started, _stopped], [1, 1], "start and end")
	_release_all()


func test_wall_blocks_and_desk_does_not() -> void:
	var player := _player()
	_sabotage(Vector3(0.0, 0.5, -1.2))
	_wall(Vector3(0.0, 0.0, -0.7), &"nav_dynamic")
	await steps(4)
	check(not player.pencil.prompt.is_empty(), "across a desk works")
	_wall(Vector3(0.0, 0.0, -0.7), &"nav_static")
	await steps(4)
	check(player.pencil.prompt.is_empty(), "through a wall does not")


func test_nearest_and_reach() -> void:
	var player := _player()
	_sabotage(Vector3(0.0, 0.5, 1.6)).label = "too far"
	await steps(4)
	check_equal(player.pencil.prompt, "", "too far away")
	_sabotage(Vector3(0.0, 0.5, 1.2)).label = "ver"
	_sabotage(Vector3(0.9, 0.5, 0.0)).label = "dichtbij"
	await steps(4)
	check_equal(player.pencil.prompt, "dichtbij", "dichtstbijzijnde")


func test_reassuring_comes_first() -> void:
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
	check_equal(witness.calmed, 1, "one press is enough")
	check(not sabotage.is_done and _started == 0, "sabotage does not start by itself")
	Input.action_release("interact")
	await steps(3)
	Input.action_press("interact")
	await steps(20)
	check(sabotage.is_done, "then it does")
	_release_all()


func test_call_out_holds_up_and_lets_go() -> void:
	_player()
	var routine := RefCounted.new()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	var behind := _staff(Vector3(0.0, 0.0, 2.0))
	person.take_control(routine, 0)
	person.rotation.y = 0.0
	await steps(4)
	await _press(&"call_out")
	check(person.controller is CallOut, "is held up")
	check(behind.controller == null, "behind you does not count")
	check(not person.take_control(routine, 0), "routine waits")
	await steps(80)
	check(-person.global_basis.z.z > 0.95, "looks at you")
	check(person.controller is CallOut, "still")
	await steps(90)
	check(person.controller == null, "free again")
	await _press(&"call_out")
	check(person.controller == null, "afkoeltijd")
	await steps(200)
	await _press(&"call_out")
	check(person.controller is CallOut, "can again")


func test_seated_stays_seated() -> void:
	_player()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	await steps(2)
	person.sit_at(Transform3D(Basis(), Vector3(0.0, 0.0, -3.0)), CharacterLook.Action.TYPE)
	await steps(4)
	await _press(&"call_out")
	await steps(5)
	check(person.is_seated, "stays seated")
	check_equal(person.look.action, CharacterLook.Action.SIT, "stops typing")
	await steps(170)
	check(person.is_seated and person.controller == null, "still seated, free again")
	check_equal(person.look.action, CharacterLook.Action.TYPE, "types on")


func test_losing_control_lets_go_at_once() -> void:
	var player := _player()
	var person := _staff(Vector3(0.0, 0.0, -3.0))
	await steps(4)
	await _press(&"call_out")
	var fright := RefCounted.new()
	person.take_control(fright, 20)
	person.walk_to(Vector3(3.0, 0.0, -3.0))
	var call_out: CallOut = player.get_node("CallOut")
	check(call_out.listener == null, "lets go at once")
	await steps(200)
	check(person.controller == fright, "fright holds him")


func test_notes_and_verdict() -> void:
	var player := _player()
	var seen := _staff(Vector3(0.0, 0.0, 4.0))
	_staff(Vector3(0.0, 0.0, 8.0))
	_staff(Vector3(4.0, 0.0, -4.0))
	_wall(Vector3(3.0, 0.0, -3.0), &"nav_static")
	await steps(30)
	check_equal(player.notebook.entries.size(), 1, "only who is near and visible")
	var entry := player.notebook.entry_of(seen.profile)
	check(entry != null, "the right one")
	player.notebook.toggle_mark(entry, Notebook.Mark.SUSPECT)
	check_equal(entry.mark, Notebook.Mark.SUSPECT, "verdacht")
	player.notebook.toggle_mark(entry, Notebook.Mark.SUSPECT)
	check_equal(entry.mark, Notebook.Mark.NONE, "gone again")
