extends TestCase
## Bureaustoel met losgedraaide gasveer.

const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://office/furniture/workstation.tscn")
const ACCIDENT := preload("res://office/accidents/chair/chair_accident.tscn")

var _workstation: Workstation
var _accident: ChairAccident
var _sabotage: Sabotage
var _person: Person


func _setup(near_misses: int) -> void:
	add_floor()
	_workstation = WORKSTATION.instantiate()
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_workstation.add_child(_accident)
	stage.add_child(_workstation)
	_sabotage = _accident.get_node("Sabotage")
	_person = _add_person(Vector3(-2, 0, 2))


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func _sit() -> void:
	_person.sit_at(_workstation.occupy(), CharacterLook.Action.TYPE)


func _stand() -> void:
	_person.is_seated = false
	_person.global_position = Vector3(-2, 0, 2)


func _launch() -> ChairLaunch:
	return _accident.get_node("Launch")


## Laat hem raken en wacht tot alles stilligt.
func _strike() -> void:
	_sabotage.perform(_person)
	_sit()
	check(await until(func() -> bool: return _launch()._step == ChairLaunch.Step.DONE, 8.0), "ongeval speelt af")
	await steps(20)


func _add_wall(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	stage.add_child(body)


func test_zonder_sabotage_gebeurt_er_niets() -> void:
	_setup(0)
	_sit()
	await steps(200)
	check(not _person.health.is_dead, "leeft nog")
	check_equal(_accident.phase, Accident.Phase.IDLE, "ongeval slaapt")
	check_equal(_accident._sag, 0.0, "stoel zakt niet")


func test_eerst_bijna_en_bij_de_volgende_keer_zitten_raak() -> void:
	_setup(1)
	var seat: Node3D = _workstation.get_node("Chair/Seat")
	var height := seat.position.y
	_sabotage.perform(_person)
	_sit()
	await steps(160)
	check(not _person.health.is_dead and _person.is_seated, "bijna: blijft gewoon zitten")
	check(seat.position.y < height - 0.1, "stoel is weggezakt")
	check_equal(_accident.phase, Accident.Phase.ARMED, "nog steeds op scherp")
	_stand()
	await steps(70)
	check(absf(seat.position.y - height) < 0.01, "lege stoel veert terug")
	check(_person.look.transform.is_equal_approx(Transform3D.IDENTITY), "wie opstaat, staat weer recht")
	_sit()
	await steps(110)
	check(_person.health.is_dead, "tweede keer is raak")
	check_equal(_person.health.last_cause, &"office_chair", "oorzaak")


func test_blijven_zitten_is_ook_raak() -> void:
	_setup(1)
	_person.add_to_group("staff")
	_sabotage.perform(_person)
	_sit()
	await steps(5 * 60)
	check(not _person.health.is_dead, "na 5 s nog niet")
	check(await until(func() -> bool: return _person.health.is_dead, 9.0), "binnen de tijd alsnog")


func test_op_tijd_opstaan_redt() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_sit()
	await steps(30)
	_stand()
	await steps(120)
	check(not _person.health.is_dead, "was al weg")
	check_equal(_accident.phase, Accident.Phase.ARMED, "wacht op de volgende")


func test_herstellen_maakt_de_stoel_weer_veilig() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_sit()
	await steps(40)
	_sabotage.restore()
	await steps(240)
	check(not _person.health.is_dead, "leeft nog")
	check_equal(_accident.phase, Accident.Phase.IDLE, "onschadelijk")
	check(_accident._sag < 0.001, "stoel staat weer op hoogte")


func test_alleen_het_slachtoffer_en_hij_eindigt_op_de_vloer() -> void:
	_setup(0)
	var colleague := _add_person(Vector3(2.0, 0, 0.74))
	_sabotage.perform(_person)
	_sit()
	var top := 0.0
	while _launch()._step != ChairLaunch.Step.DONE:
		await get_tree().physics_frame
		top = maxf(top, _person.look.bone_position("Head").y)
	await steps(30)
	check(top > 2.4 and top < 3.0, "hoofd raakt het plafond (%.2f)" % top)
	check(_person.health.is_dead, "slachtoffer is dood")
	check(not colleague.health.is_dead, "collega op 2 m leeft")
	check(absf(_person.global_position.y) < 0.02, "ligt op de vloer")
	check(_person.global_basis.y.dot(Vector3.UP) > 0.999, "ligt recht")
	for bone: String in ["Head", "Hips", "Foot.L"]:
		check(absf(_person.look.bone_position(bone).y) < 0.25, "%s ligt laag" % bone)
	check_equal(_person.look.action, CharacterLook.Action.DEAD, "houding")


func test_landt_binnen_een_krappe_ruimte() -> void:
	_setup(0)
	_add_wall(Vector3(0, 1.5, 1.7), Vector3(6, 3, 0.2)) # vlak achter de stoel
	_add_wall(Vector3(1.6, 1.5, 0), Vector3(0.2, 3, 6))
	_add_wall(Vector3(-3.0, 1.5, 0), Vector3(0.2, 3, 6))
	await steps(2)
	await _strike()
	for bone: String in ["Head", "Hips", "Foot.L", "Foot.R"]:
		var at := _person.look.bone_position(bone)
		check(at.z < 1.6 and at.x > -2.9 and at.x < 1.5, "%s binnen de muren (%s)" % [bone, at])


func test_collega_op_de_landingsplek() -> void:
	for enabled: bool in [true, false]:
		_setup(0)
		_accident.can_hit_bystander = enabled
		_workstation.occupy()
		await steps(2)
		var colleague := _add_person(_accident.landing_point() + Vector3(0.4, 0, 0.3))
		await _strike()
		check_equal(colleague.health.is_dead, enabled, "collega geraakt")
		for child in stage.get_children():
			child.free()


func test_landen_in_een_plas_onder_stroom() -> void:
	_setup(0)
	_workstation.occupy()
	await steps(2)
	var spill: Spill = load("res://core/spill.tscn").instantiate()
	spill.position = _accident.landing_point()
	spill.radius = 0.5 # niet tot onder de stoel
	stage.add_child(spill)
	spill.add_trait(Traits.Type.POWERED)
	_sabotage.perform(_person)
	_sit()
	var twitched := func() -> bool: return _person.health.is_dead and _person.look.position.y > 0.05
	check(await until(twitched, 8.0), "stuiptrekt in de plas")
	await steps(120)
	check_equal(_person.health.last_cause, &"office_chair", "de stoel was het, niet de plas")
	check(_person.look.transform.is_equal_approx(Transform3D.IDENTITY), "na het stuiptrekken ligt hij stil")


func test_teksten() -> void:
	check(ChairAccident.REPORTS.size() >= 5, "genoeg meldingen")
	for text in ChairAccident.REPORTS:
		check(text.contains("{naam}"), "naam ontbreekt: " + text)


func test_demo_loopt() -> void:
	var demo: Node3D = load("res://office/accidents/chair/chair_demo.tscn").instantiate()
	stage.add_child(demo)
	check(await until(func() -> bool: return demo.get_node("Person").health.is_dead, 14.0), "demo eindigt raak")
