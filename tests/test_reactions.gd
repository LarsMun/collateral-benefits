extends TestCase

const SPILL := preload("res://core/spill.tscn")
const PERSON := preload("res://people/person.tscn")


func _spill(x: float, extra: Array[Traits.Type] = []) -> Spill:
	var spill: Spill = SPILL.instantiate()
	spill.traits = extra.duplicate()
	spill.position.x = x
	stage.add_child(spill)
	return spill


func _cable(x: float) -> Reactive:
	var cable := Reactive.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 0.6, 0.6)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	cable.add_child(collision)
	cable.position.x = x
	stage.add_child(cable)
	return cable


func test_water_plus_stroom_geeft_vloer_onder_stroom() -> void:
	var water := _spill(0.0)
	var cable := _cable(0.8)
	await steps(4)
	check(not water.has_trait(Traits.Type.POWERED), "zonder stroom is de plas veilig")
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(water.has_trait(Traits.Type.POWERED), "plas naast een stroombron staat onder stroom")
	check(not water.owns_trait(Traits.Type.POWERED), "de plas is zelf geen bron")


func test_stroom_loopt_door_een_keten_en_stopt_weer() -> void:
	var cable := _cable(0.0)
	var near := _spill(1.0)
	var middle := _spill(2.6)
	var far := _spill(4.2)
	var apart := _spill(9.0)
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(near.has_trait(Traits.Type.POWERED), "eerste plas")
	check(middle.has_trait(Traits.Type.POWERED), "tweede plas")
	check(far.has_trait(Traits.Type.POWERED), "derde plas")
	check(not apart.has_trait(Traits.Type.POWERED), "losse plas blijft veilig")
	middle.queue_free()
	await steps(6)
	check(near.has_trait(Traits.Type.POWERED), "eerste plas houdt stroom")
	check(not far.has_trait(Traits.Type.POWERED), "keten is onderbroken")
	cable.remove_trait(Traits.Type.POWERED)
	await steps(4)
	check(not near.has_trait(Traits.Type.POWERED), "stroom eraf")


func test_droog_voorwerp_geleidt_niet() -> void:
	var cable := _cable(0.0)
	var dry := _cable(0.4)
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(not dry.has_trait(Traits.Type.POWERED), "droog voorwerp krijgt geen stroom")
	dry.add_trait(Traits.Type.WET)
	await steps(4)
	check(dry.has_trait(Traits.Type.POWERED), "nat voorwerp wel")


func test_persoon_in_plas_overlijdt_zodra_er_stroom_op_komt() -> void:
	add_floor()
	var cable := _cable(0.8)
	_spill(0.0)
	var person: Person = PERSON.instantiate()
	stage.add_child(person)
	await steps(10)
	check(not person.health.is_dead, "water alleen is onschuldig")
	var causes: Array[StringName] = []
	var listener := func(_who: Person, cause: StringName) -> void: causes.append(cause)
	Events.person_died.connect(listener)
	cable.add_trait(Traits.Type.POWERED)
	await steps(6)
	Events.person_died.disconnect(listener)
	check(person.health.is_dead, "persoon is overleden")
	check_equal(causes, [Spill.CAUSE] as Array[StringName], "één keer gemeld, met oorzaak")


func test_zeepsop_laat_uitglijden_maar_is_niet_dodelijk() -> void:
	add_floor()
	_spill(0.0, [Traits.Type.SLIPPERY])
	var person: Person = PERSON.instantiate()
	person.position = Vector3(0.0, 0.0, 0.3)
	stage.add_child(person)
	var fell := await until(func() -> bool: return person.is_slipping(), 1.0)
	check(fell, "persoon glijdt uit")
	await steps(90)
	check(not person.health.is_dead, "uitglijden alleen is niet dodelijk")
	check(person.global_position.length() > 1.5, "persoon is doorgegleden")
