extends TestCase
## What the player does directly with people: knocking out, frisking, dragging,
## stashing and finishing off.

const PLAYER := preload("res://player/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const CLOSET := preload("res://world/furniture/broom_closet.tscn")
const LEVEL := preload("res://office/play_office.tscn")
const HUD := preload("res://ui/office_hud.tscn")
const KEYS: Array[StringName] = [&"interact", &"move_left", &"move_right", &"move_up", &"move_down", &"hurry"]

var _player: Consultant
var _log: Array[StringName] = []


func _ready() -> void:
	PeopleEvents.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	PeopleEvents.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))
	PeopleEvents.alarm_cleared.connect(func() -> void: _log.append(&"cleared"))
	PeopleEvents.player_caught.connect(func(_g: Person) -> void: _log.append(&"caught"))
	Events.sabotage_started.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"started"))
	Events.sabotage_stopped.connect(func(_s: Sabotage, _a: Node3D) -> void: _log.append(&"stopped"))


# --- Helpers ---

## The player stands at `at` and looks towards -Z.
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


## Looks towards -Z, unless stated otherwise.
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


## Knocked out and still.
func _down(person: Person) -> void:
	person.knock_out(KnockOut.SECONDS)
	await until(func() -> bool: return PersonActions.of(person).is_lying(), 4.0)


func _place_at(sabotage: Sabotage) -> void:
	_player.global_position = Vector3(sabotage.global_position.x, 0, sabotage.global_position.z) + Vector3(0.25, 0, 0)
	await steps(4)


## Walks with the keys; without a camera that is simply along the axes.
func _walk(key: StringName, condition: Callable, seconds: float) -> bool:
	Input.action_press(key)
	var done := await until(condition, seconds)
	Input.action_release(key)
	return done


# --- Knocking out ---

func test_from_behind_yes_from_the_front_no() -> void:
	_setup(Vector3(0, 0, -0.9)) # he faces the player
	var person := _person(Vector3.ZERO)
	await steps(40)
	check_equal(_player.pencil.prompt, "", "nothing from the front")
	await _hold(0.6)
	check(not person.is_helpless(), "still standing")
	_player.global_position = Vector3(0.95, 0, 0)
	await steps(40)
	check_equal(_player.pencil.prompt, "", "nothing from the side")
	_player.global_position = Vector3(0, 0, 0.9)
	await steps(5)
	check_equal(_player.pencil.prompt, "", "not at once")
	await steps(25)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_KNOCK_OUT"), "from behind it works")
	await _hold(0.6)
	check(person.is_unconscious() and not person.health.is_dead, "unconscious")
	check_equal(_log.count(&"started"), 1, "started once")
	check_equal(_log.count(&"stopped"), 1, "and finished once")


func test_walking_past_gives_no_prompt_following_does() -> void:
	_setup(Vector3(-2.5, 0, 0.8))
	var person := _person(Vector3.ZERO)
	var seen := [false]
	await _walk(&"move_right", func() -> bool:
		seen[0] = seen[0] or _player.pencil.prompt != ""
		return _player.global_position.x > 2.0, 5.0)
	check(not seen[0], "whoever walks past sees nothing")
	_player.global_position = Vector3(0, 0, 1.0)
	person.walk_to(Vector3(0, 0, -12))
	Input.action_press("move_up")
	check(await until(_prompt_is(Texts.one("ACTION_KNOCK_OUT")), 2.0), "following him it works")
	Input.action_press("interact")
	check(await until(person.is_helpless, 1.0), "hit while walking too")
	_release()


func test_not_seated_and_not_with_a_hunting_guard() -> void:
	_setup(Vector3(0, 0, 0.9))
	var person := _person(Vector3.ZERO, 0.0, StaffProfile.Job.GUARD)
	person.sit_at(Transform3D.IDENTITY)
	await steps(30)
	check_equal(_player.pencil.prompt, "", "not while seated")
	person.act(CharacterLook.Action.IDLE)
	var actions := PersonActions.of(person)
	await steps(40)
	check(actions.knock_out.can_perform(), "a calm guard can")
	var duty := Watcher.attach_to(person) as GuardDuty
	duty.state = GuardDuty.State.GO_LOOK
	check(not actions.knock_out.can_perform(), "a hunting one cannot")
	duty.state = GuardDuty.State.OFF


func test_closer_sabotage_comes_first() -> void:
	_setup(Vector3(0, 0, 1.0))
	_person(Vector3.ZERO)
	var other := Sabotage.new()
	other.position = Vector3(0.5, 0, 1.2)
	stage.add_child(other)
	await steps(40)
	check_equal(_player.pencil.prompt, Texts.one(other.label), "the object first")


func test_witness_sees_knock_out() -> void:
	_setup(Vector3(0, 0, 0.9))
	_person(Vector3.ZERO)
	_witness(Vector3(4, 0, 0.5), Vector3(0, 0, 0.5))
	await steps(25)
	await _hold(0.6)
	check(_log.has(&"alarmed"), "witness is startled")


# --- On the ground ---

func test_frisking_and_the_spot_decides_what_e_does() -> void:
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
		check_equal(_player.pencil.prompt, feet_first[sabotage], "prompt per spot")
	await _place_at(actions.frisk)
	check_equal(_player.pencil.alternatives.size(), 2, "the other two are listed")
	await _hold(1.0)
	check(Items.of(_player).has(&"wrench"), "player has the wrench")
	check(not Items.of(person).has(&"wrench"), "he no longer does")
	await steps(20)
	check(stage.find_child("Pocket", true, false).visible, "pocket in view")
	check(_player.pencil.prompt != Texts.one("ACTION_FRISK"), "nothing left to take")


func test_colleague_wakes_an_unconscious_person() -> void:
	_setup(Vector3(9, 0, 9))
	var person := _person(Vector3.ZERO)
	var colleague := _witness(Vector3(4, 0, 0), Vector3.ZERO)
	await _down(person)
	check(await until(func() -> bool: return not person.is_unconscious(), 10.0), "woken up")
	check(colleague.global_position.distance_to(person.global_position) < 2.0, "he came over")
	check(not _log.has(&"alarmed") and not _log.has(&"raised"), "without alarm")
	await steps(150)
	check(not person.look.is_busy(), "stands again")
	check(colleague.controller == null and person.controller == null, "both free again")


func test_pencil_raises_alarm_an_accident_does_not() -> void:
	for cause: StringName in [PencilReview.CAUSE, &"office_chair"]:
		_setup(Vector3(3, 0, 3))
		var person := _person(Vector3.ZERO)
		await _down(person)
		if cause == PencilReview.CAUSE:
			await _place_at(PersonActions.of(person).review)
			await _hold(1.4)
			check_equal(person.health.last_cause, cause, "cause")
		else:
			person.health.take_damage(INF, cause)
		check(person.health.is_dead, "dead")
		_player.global_position = Vector3(25, 0, 25)
		_guard_spot(Vector3(8, 0, 0))
		_witness(Vector3(4, 0, 0), Vector3.ZERO)
		var guard := _witness(Vector3(9, 0, 1), Vector3(20, 0, 1), StaffProfile.Job.GUARD)
		_log.clear()
		if cause == PencilReview.CAUSE:
			check(await until(func() -> bool: return _log.has(&"raised"), 12.0), "security called")
			check(await until(func() -> bool: return guard.global_position.distance_to(person.global_position) < 3.0, 10.0), "guard goes to the body")
			check(await until(func() -> bool: return _log.has(&"cleared"), 40.0), "and gives up")
			check(not _log.has(&"caught"), "the player is not caught")
			_log.clear()
			await steps(300)
			check(not _log.has(&"raised"), "one report per body")
		else:
			await steps(400)
			check(not _log.has(&"alarmed") and not _log.has(&"raised"), "an accident is no alarm")
		for child in stage.get_children():
			child.free()


# --- Dragging ---

## Takes the feet and returns the grip.
func _grab(person: Person) -> BodyGrip:
	await _down(person)
	var feet := PersonActions.of(person).drag.global_position
	_player.global_position = Vector3(feet.x, 0, feet.z - 0.4)
	await steps(4)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_DRAG"), "at the feet")
	await _hold(0.4)
	check(_player.grip.is_dragging(), "holds him")
	return _player.grip


func test_dragging_through_a_door() -> void:
	_setup(Vector3(0, 0, -3))
	# Wall across with a 1.5 m door. He lies to the side, so there is a corner to turn.
	_wall(Vector3(-3.75, 1.5, -3), Vector3(6, 3, 0.25))
	_wall(Vector3(3.75, 1.5, -3), Vector3(6, 3, 0.25))
	var person := _person(Vector3(1.9, 0, 0))
	var grip := await _grab(person)
	check(_log.count(&"started") == 2, "dragging is suspicious in itself")
	var from := _player.global_position
	Input.action_press("hurry")
	await _walk(&"move_left", func() -> bool: return _player.global_position.x < 0.0, 6.0)
	Input.action_release("hurry")
	check(_player.velocity.length() < _player.speed * 0.62, "slow, even with Shift")
	check(from.distance_to(_player.global_position) > 1.5, "makes progress")
	var inside := [false]
	var passed := func() -> bool:
		for bone: String in ["Head", "Hips", "Torso"]:
			var at := person.look.bone_position(bone)
			inside[0] = inside[0] or (absf(at.z + 3.0) < 0.12 and absf(at.x) > 0.75)
		return person.look.bone_position("Head").z < -3.6
	check(await _walk(&"move_up", passed, 12.0), "all the way through the door")
	check(not inside[0], "never in the wall")
	check(grip.is_dragging(), "still holding")
	await _hold(0.05)
	check(not grip.is_dragging(), "E again lets go")
	check_equal(_log.count(&"started"), _log.count(&"stopped"), "neatly signed off")
	check(person.is_unconscious(), "still lies there")
	await steps(30)
	check(PersonActions.of(person).is_lying(), "lies flat")


func test_wall_holds_back_the_body() -> void:
	_setup(Vector3(0, 0, -3))
	var person := _person(Vector3.ZERO)
	await _grab(person)
	_wall(Vector3(1.2, 1.5, 0.9), Vector3(0.25, 3, 1.4)) # only beside the body
	Input.action_press(&"move_right")
	await steps(180)
	Input.action_release(&"move_right")
	check(person.look.bone_position("Head").x < 1.1 or person.look.bone_position("Head").z < 0.2, "head not through the wall")
	_player.grip.let_go()


func test_witness_sees_dragging() -> void:
	_setup(Vector3(0, 0, -3))
	var person := _person(Vector3.ZERO)
	var witness := _witness(Vector3(4, 0, 0), Vector3(20, 0, 0)) # back turned
	await _grab(person)
	check(not _log.has(&"alarmed"), "nothing seen yet")
	witness.rotation.y = PI / 2.0
	check(await until(func() -> bool: return _log.has(&"alarmed"), 2.0), "sees the dragging")


func test_waking_dying_and_vanishing_while_dragging() -> void:
	for ending: StringName in [&"wakes", &"player_dies", &"freed", &"caught"]:
		_setup(Vector3(0, 0, -3))
		var person := _person(Vector3.ZERO)
		var grip := await _grab(person)
		await steps(5)
		match ending:
			&"wakes": person.wake()
			&"player_dies": _player.health.take_damage(INF, &"test")
			&"freed": person.free()
			&"caught": PeopleEvents.player_caught.emit(person)
		await steps(5)
		check(not grip.is_dragging(), "released after " + ending)
		check_equal(grip.get_child_count(), 0, "capsule gone after " + ending)
		check_equal(_log.count(&"started"), _log.count(&"stopped"), "signed off after " + ending)
		if ending == &"wakes":
			await steps(150)
			check(absf(person.global_position.y) < 0.05 and not person.look.is_busy(), "gets up")
			check_equal(person.look.action, CharacterLook.Action.IDLE, "an ordinary person again")
		for child in stage.get_children():
			child.free()


# --- Closet ---

func test_into_the_closet_and_out() -> void:
	_setup(Vector3(0, 0, -3))
	var closet: BroomCloset = CLOSET.instantiate()
	closet.position = Vector3(0, 0, -4)
	stage.add_child(closet)
	var person := _person(Vector3.ZERO)
	await _grab(person)
	check_equal(_player.pencil.prompt, Texts.one("ACTION_RELEASE"), "still too far from the closet")
	check(await _walk(&"move_up", _prompt_is(Texts.one("ACTION_STASH")), 8.0), "at the closet")
	await steps(15)
	await _hold(0.8)
	check(closet.occupant == person and person.is_hidden, "is inside")
	check(not _player.grip.is_dragging(), "hands free")
	check(await until(func() -> bool: return not closet.is_moving(), 3.0), "door closed")
	check(not person.look.visible, "not visible")
	check(closet.occupant.is_unconscious(), "and still unconscious")
	var colleague := _witness(Vector3(2, 0, -2), closet.position)
	await steps(200)
	check(person.is_unconscious() and colleague.controller == null, "nobody finds him")
	check(person.controller == person, "the routine does not have him")
	colleague.queue_free()

	var second := _person(Vector3(0, 0, 0))
	await _down(second)
	_player.grip.take(second)
	check(not closet.get_node("Stash").can_be_done_by(_player), "one per closet")
	_player.grip.let_go()
	check(closet.get_node("Stash").can_be_done_by(_player), "taking out works")
	closet._thump()
	check(closet.take_out() == person, "even in the middle of the banging")
	await steps(60)
	check(not person.is_hidden and person.look.visible and person.is_unconscious(), "lies outside again")
	check(PersonActions.of(person).is_lying(), "lying flat")
	check(absf(person.look.bone_position("Head").z - person.global_position.z) < 0.1, "parallel to the closet")


func test_a_dead_person_works_too() -> void:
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
	check(not _log.has(&"alarmed"), "in the closet nobody finds him")


# --- On the floor ---

func test_floor_closets_routine_and_chair() -> void:
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	stage.add_child(level)
	check(await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() >= 12, 10.0), "staff")
	_player = level.get_node("Floor/Player")
	var closets := get_tree().get_nodes_in_group("broom_closets")
	check_equal(closets.size(), 2, "two closets")
	await steps(60)
	var map := _player.get_world_3d().navigation_map
	for closet: BroomCloset in closets:
		var front: Vector3 = closet.global_transform * Vector3(0, 0, 0.95)
		var nearest := NavigationServer3D.map_get_closest_point(map, front)
		check(Reach.flat_distance(nearest, front) < 0.4, "you can stand in front of the closet")

	var person := get_tree().get_first_node_in_group("staff") as Person
	PersonActions.attach_to(person)
	person.stand_up()
	person.knock_out(75.0)
	(closets[0] as BroomCloset).put_in(person)
	await steps(120)
	check(not Routine.of(person).can_chat(), "no chat with whoever is in the closet")
	check(not Routine.of(person).invite(_player.global_position, 0.0), "not to the cake")
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		check(spot.occupant != person, "holds no spot")

	var sabotage: Sabotage = get_tree().get_nodes_in_group("workstations")[0].get_node("ChairAccident/Sabotage")
	check(not sabotage.can_be_done_by(_player), "chair not without wrench")
	Items.of(_player).add(&"wrench")
	Items.of(_player).add(&"gas_spring")
	check(not sabotage.can_be_done_by(_player), "chair not with colleagues around")
	check_equal(sabotage.blocked_reason(_player), Texts.one("BLOCKED_COLLEAGUES"), "and it says so")
