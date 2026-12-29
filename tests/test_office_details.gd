extends TestCase
## Footsteps, a hidden knife, luring someone away and surfaces that flicker.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _player: Consultant


func _start() -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(5)
	_player = get_tree().get_first_node_in_group("player")


func _desk(index: int) -> Workstation:
	return get_tree().get_nodes_in_group("workstations")[index]


# --- Voetstappen ---

func test_every_floor_sounds_different() -> void:
	await _start()
	for place: Array in [[Vector3(4, 0, 11.8), &"tile"], [Vector3(0, 0, 4.5), &"carpet"], [Vector3(-9, 0, -10.6), &"carpet"],
			[Vector3(16, 0, -3), &"metal"], [Vector3(-16, 0, 1), &"vinyl"], [Vector3(15, 0, -10), &"concrete"]]:
		check_equal(Footsteps.floor_at(get_tree(), place[0]), place[1], "floor at %s" % place[0])
	Stain.add(_level, Vector3(0, 0, 4.5), 0.5)
	check_equal(Footsteps.floor_at(get_tree(), Vector3(0, 0, 4.5)), &"wet", "in a puddle")
	for kind: StringName in Footsteps.VOLUME:
		for i in Footsteps.VARIANTS:
			check(ResourceLoader.exists(Footsteps.FOLDER % [kind, i + 1]), "%s %d bestaat" % [kind, i + 1])


func test_one_step_per_foot() -> void:
	add_floor(60.0)
	_player = preload("res://people/consultant.tscn").instantiate()
	stage.add_child(_player)
	await steps(5)
	var feet: Footsteps = _player.get_node("Footsteps")
	var count := [0]
	var before := 1.0
	Input.action_press("move_right")
	await steps(30)
	var start := _player.global_position
	for i in 300:
		await steps(1)
		if feet._since < before:
			count[0] += 1
		before = feet._since
	Input.action_release("move_right")
	var length := start.distance_to(_player.global_position) / maxf(count[0], 1.0)
	check(length > 0.55 and length < 1.2, "%d steps of %.2f m" % [count[0], length])


# --- Hiding a knife ---

func test_wegstoppen() -> void:
	await _start()
	var knife := ThrownItem.make(_level, ThrownItem.Kind.CAKE_KNIFE, _player.global_position)
	_player.fight.take_weapon(knife)
	check(_player.fight.shows_blade(), "out in the open")
	_player.fight.toggle_hidden()
	check(not _player.fight.shows_blade() and not knife.visible and _player.fight.weapon == knife, "in his coat")
	_player.fight.toggle_hidden()
	check(_player.fight.shows_blade() and knife.visible, "and out again")
	var bin := ThrownItem.make(_level, ThrownItem.Kind.BIN, _player.global_position)
	_player.fight.take_weapon(bin)
	_player.fight.toggle_hidden()
	check(_player.fight.drawn() == bin, "a bin does not fit in his coat")


func _with_witness(kind: ThrownItem.Kind) -> Watcher:
	add_floor(60.0)
	_player = preload("res://people/consultant.tscn").instantiate()
	stage.add_child(_player)
	var person: Person = preload("res://people/person.tscn").instantiate()
	person.position = Vector3(0, 0, 3)
	person.profile = StaffProfile.new()
	stage.add_child(person)
	Watcher.attach_to(person)
	await steps(3)
	_player.fight.take_weapon(ThrownItem.make(stage, kind, Vector3.UP))
	return Watcher.of(person)


func test_a_knife_stands_out_and_hiding_it_helps() -> void:
	var watcher: Watcher = await _with_witness(ThrownItem.Kind.CAKE_KNIFE)
	check(await until(func() -> bool: return watcher.has_warned_blade, 4.0), "first a warning")
	check(not watcher._is_busy(), "no alarm yet")
	_player.fight.toggle_hidden()
	await steps(400)
	check(not watcher._is_busy() and watcher.suspicion == 0.0, "weggestopt, dus klaar")
	check(not watcher.saw_player, "and no witness")


func test_walking_on_with_a_knife_raises_alarm() -> void:
	var watcher: Watcher = await _with_witness(ThrownItem.Kind.SCISSORS)
	check(await until(func() -> bool: return watcher._is_busy(), 10.0), "he fetches security")


func test_a_mug_is_innocent() -> void:
	var watcher: Watcher = await _with_witness(ThrownItem.Kind.MUG)
	await steps(300)
	check(not watcher.has_warned_blade and watcher.suspicion == 0.0, "nobody looks up")


# --- Weglokken ---

func test_lure_someone_to_the_server_room() -> void:
	await _start()
	var panel: PatchPanel = _level.get_node("PatchPanel")
	check(not panel.can_be_done_by(_player), "without a number it fails")
	var desk := _desk(3)
	var person := panel.owner_of(desk)
	check(person != null, "someone works there")
	(desk.get_node("NetworkLabel") as NetworkLabel).perform(_player)
	check_equal(panel.noted, desk, "nummer genoteerd")
	_player.global_position = Vector3(0, 0.05, 2.4)
	check(panel.perform(_player), "losgekoppeld")
	check_equal(panel.victim, person, "the right person")
	var room := OfficeRoom.at(get_tree(), PatchPanel.STAND)
	check(await until(func() -> bool: return room.contains(person.global_position), 60.0), "comes to the server room")
	check(await until(func() -> bool: return panel.victim == null, 60.0), "and leaves again")
	check(panel.can_be_done_by(_player), "it can be done again")
	person.health.take_damage(INF, &"computer")
	check(not panel.can_be_done_by(_player), "nobody comes to an empty spot")


# --- Plattegrond ---

func test_map_knows_walls_and_furniture() -> void:
	await _start()
	var clipboard: Clipboard = _level.get_node("Clipboard")
	clipboard.open()
	clipboard.show_tab(Clipboard.Tab.MAP)
	await steps(5)
	var map: FloorMap = clipboard.get_node("Board/Pages/Map/Drawing")
	map._measure()
	check(map._walls.size() > 30, "muren: %d" % map._walls.size())
	check(map._furniture.size() > 40, "meubels: %d" % map._furniture.size())
