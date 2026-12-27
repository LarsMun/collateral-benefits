extends TestCase

const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://office/furniture/workstation.tscn")
const ACCIDENT := preload("res://office/accidents/computer/computer_accident.tscn")
const SPILL := preload("res://core/spill.tscn")

var _desk: Workstation
var _accident: ComputerAccident
var _sabotage: Sabotage


func _setup(near_misses: int = 1) -> void:
	add_floor()
	_desk = WORKSTATION.instantiate()
	_desk.seed = 5
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_accident.buildup_time = 0.4
	_accident.settle_time = 0.2
	_desk.add_child(_accident)
	stage.add_child(_desk)
	_sabotage = _accident.get_node("Sabotage")


func _person(at: Vector3, group: bool = true) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	if group:
		person.add_to_group("staff")
	return person


func _typist(group: bool = true) -> Person:
	var person := _person(Vector3.ZERO, group)
	person.sit_at(_desk.occupy(), CharacterLook.Action.TYPE)
	return person


func _clip_of(person: Person) -> String:
	return person.look.get_node("Rig/AnimationPlayer").current_animation


func test_zonder_sabotage_gebeurt_er_niets() -> void:
	_setup(0)
	var person := _typist()
	await steps(120)
	check(not person.health.is_dead, "typen is veilig")
	check_equal(_accident.phase, Accident.Phase.IDLE, "niet op scherp")


func test_eerst_bijna_dan_raak_en_buurman_blijft_leven() -> void:
	_setup()
	var person := _typist()
	var neighbour := _person(_desk.occupy().origin + Vector3(2, 0, 0))
	check(_sabotage.perform(neighbour), "kabel is open te peuteren")
	var near := [0]
	var listener := func(_which: Accident, phase: Accident.Phase) -> void:
		near[0] += int(phase == Accident.Phase.NEAR_MISS)
	Events.accident_phase_changed.connect(listener)
	check(await until(func() -> bool: return near[0] == 1, 3.0), "bijna-moment")
	await steps(3)
	check(not person.health.is_dead, "de eerste keer gaat het net goed")
	check_equal(_clip_of(person), "shock/flinch", "hij schrikt")
	await steps(165)
	check_equal(_clip_of(person), "type", "daarna typt hij door")
	check(await until(func() -> bool: return person.health.is_dead, 5.0), "de tweede keer is raak")
	Events.accident_phase_changed.disconnect(listener)
	check_equal(near[0], 1, "precies één bijna-moment")
	check_equal(person.health.last_cause, &"computer", "oorzaak")
	check(person.controller == _accident, "ongeval heeft de besturing")
	await steps(300)
	check(not neighbour.health.is_dead, "buurman op 2 m blijft leven")
	check(not _accident.get_node("Desk").has_trait(Traits.Type.POWERED), "na de klap is de stroom eraf")
	# Vooroverliggen: hoofd laag en boven het bureau, voor de zitting.
	var head := _desk.to_local(person.look.bone_position("Head"))
	check(head.y > 0.76 and head.y < 1.0, "hoofd ligt op bureauhoogte (%s)" % head)
	check(absf(head.x) < 0.3 and head.z < 0.45, "hoofd ligt bij het toetsenbord (%s)" % head)


func test_iemand_die_staat_of_wegloopt_wordt_niet_geraakt() -> void:
	_setup(0)
	var bystander := _person(_desk.occupy().origin + Vector3(0, 0, 0.1))
	_sabotage.perform(bystander)
	await steps(90)
	check(not bystander.health.is_dead, "staan is geen typen")
	bystander.queue_free()
	var person := _typist()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	person.is_seated = false
	person.global_position += Vector3(0, 0, 3)
	await steps(60)
	check(not person.health.is_dead, "op tijd weg")
	check_equal(_accident.phase, Accident.Phase.ARMED, "blijft op scherp voor de volgende")


func test_vindt_ook_iemand_buiten_de_groep() -> void:
	_setup(0)
	var person := _typist(false)
	_sabotage.perform(person)
	check(await until(func() -> bool: return person.health.is_dead, 3.0), "gevonden via de Area3D")


func test_plas_bij_het_bureau_treft_wie_erin_staat() -> void:
	_setup(0)
	var typist := _typist()
	var spill: Spill = SPILL.instantiate()
	spill.radius = 0.6
	spill.position = Vector3(1.3, 0, 0.7)
	stage.add_child(spill)
	var wet := _person(spill.position)
	var dry := _person(Vector3(3.0, 0, 0.7))
	await steps(10)
	_sabotage.perform(dry)
	await steps(10)
	check(not spill.has_trait(Traits.Type.POWERED), "voor de klap is de plas veilig")
	check(await until(func() -> bool: return typist.health.is_dead, 3.0), "typist geraakt")
	await steps(5)
	check(wet.health.is_dead, "wie in de plas staat ook")
	check_equal(wet.health.last_cause, Spill.CAUSE, "via de plas")
	check_equal(_clip_of(wet), "shock/standing", "hij schokt staand")
	check(not dry.health.is_dead, "wie droog staat niet")
	await steps(100)
	check(not spill.has_trait(Traits.Type.POWERED), "daarna is de plas weer veilig")


func test_herstellen_maakt_het_onschadelijk() -> void:
	_setup(0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.5, 0)
	lamp.light_energy = 2.0
	stage.add_child(lamp)
	var person := _typist()
	_sabotage.perform(person)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	await steps(10)
	var screen: MeshInstance3D = _desk.get_node("Computer/Screen")
	check(screen.get_surface_override_material(0) != null, "scherm flikkert")
	_sabotage.restore()
	await steps(120)
	check(not person.health.is_dead, "op tijd hersteld")
	check_equal(_accident.phase, Accident.Phase.IDLE, "niet meer op scherp")
	check(screen.get_surface_override_material(0) == null, "scherm is weer gewoon")
	check(is_equal_approx(lamp.light_energy, 2.0), "lamp brandt weer gewoon")
	check(_sabotage.can_perform(), "kan opnieuw gesaboteerd worden")


func test_meldingen() -> void:
	check(ComputerAccident.REPORTS.size() >= 5, "genoeg teksten")
	for text in ComputerAccident.REPORTS:
		check(not text.format({"naam": "J. Bakker"}).contains("{"), "plekhouder ingevuld: " + text)
