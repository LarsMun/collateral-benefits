extends TestCase
## The player together with real witnesses, routine, dossier and camera.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const PLAYER := preload("res://player/consultant.tscn")
const PERSON := preload("res://people/person.tscn")
const FLOOR := preload("res://office/office_floor.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")

var _alarmed: int = 0
var _calmed: int = 0


class FakeRig:
	extends Node
	var offsets: Array[float] = []

	func set_side_offset(fraction: float) -> void:
		offsets.append(fraction)


func _ready() -> void:
	PeopleEvents.person_alarmed.connect(func(_p: Person) -> void: _alarmed += 1)
	PeopleEvents.person_calmed.connect(func(_p: Person) -> void: _calmed += 1)


func test_witness_sees_the_work_and_can_be_reassured() -> void:
	_alarmed = 0
	_calmed = 0
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	var sabotage := Sabotage.new()
	sabotage.position = Vector3(1.0, 0.0, 0.0)
	sabotage.work_time = 5.0
	stage.add_child(sabotage)
	var person: Person = PERSON.instantiate()
	person.position = Vector3(0.0, 0.0, 1.3) # looks at the player
	stage.add_child(person)
	Watcher.attach_to(person)
	await steps(4)
	check_equal(player.pencil.prompt, Texts.one(sabotage.label), "first just sabotage")
	Input.action_press("interact")
	check(await until(func() -> bool: return _alarmed == 1, 3.0), "the witness notices")
	Input.action_release("interact")
	await steps(3)
	check_equal(player.pencil.prompt, Texts.one(Pencil.CALM_TEXT), "reassuring comes first")
	Input.action_press("interact")
	await steps(3)
	Input.action_release("interact")
	check_equal(_calmed, 1, "reassured")
	check(not sabotage.is_done, "not sabotaged by accident")


func test_routine_continues_after_call_out() -> void:
	var level := FLOOR.instantiate()
	stage.add_child(level)
	var spawner := StaffSpawner.new()
	spawner.staff = OFFICE_STAFF
	spawner.staff_seed = 7
	spawner.autostart = false
	level.add_child(spawner)
	await steps(30)
	spawner.spawn()
	await steps(10)
	var player: Consultant = level.get_node("Player")
	var person: Person = null
	for profile in spawner.profiles:
		if person == null and profile.role == Roles.EMPLOYEE:
			person = profile.person
	var routine := person.controller
	check(routine is Routine, "routine has him")
	player.global_position = person.global_position + Vector3(0.0, 0.0, 1.5)
	player.rotation.y = 0.0
	await steps(3)
	Input.action_press("call_out")
	await steps(2)
	Input.action_release("call_out")
	var call_out: CallOut = player.get_node("CallOut")
	check(call_out.listener != null, "someone listens")
	if call_out.listener == null:
		return
	person = call_out.listener
	await steps(100)
	check(person.controller == call_out, "held up")
	check(await until(func() -> bool: return person.controller is Routine, 10.0), "routine picks him up again")


func test_dossier_and_camera() -> void:
	var rig := FakeRig.new()
	rig.add_to_group("camera_rig")
	stage.add_child(rig)
	var assignment := Assignment.new()
	assignment.random_seed = 3
	stage.add_child(assignment)
	var profiles: Array[StaffProfile] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for look in Appearance.random_group(rng, Appearance.Role.OFFICE, 6):
		var profile := StaffProfile.new()
		profile.title = "junior synergy coordinator"
		profile.appearance = look
		profiles.append(profile)
	PeopleEvents.staff_ready.emit(profiles)
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	stage.add_child(clipboard)
	clipboard.open()
	await steps(20)
	var folder := clipboard.get_node("Board/Pages/Dossier")
	check_equal(folder.get_child_count(), 2, "page loaded")
	var page := folder.get_child(1) as DossierPage
	check(page != null and page.is_visible_in_tree(), "DossierPage in view")
	check_equal(page.size, (folder as Control).size, "fills the sheet")
	check_equal((page.get_node("%Number") as Label).text, assignment.dossier.number, "dossier number")
	clipboard.close()
	check_equal(rig.offsets, [0.5, 0.0] as Array[float], "camera shifts over and back")
