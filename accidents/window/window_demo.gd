extends Node3D
## Test setup for the window accident. The window is already sabotaged. The first
## one goes to lean; then a colleague comes to look, with a puddle on the way. R starts
## over.

const PERSON := preload("res://people/person.tscn")
const ACCIDENT := preload("res://accidents/window/window_accident.tscn")
const PUDDLE := Vector3(-6.4, 0, -1.9)

@onready var _spot: Spot = $Rooms/OpenOffice/Window1

var accident: WindowAccident


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, 2)
	accident = ACCIDENT.instantiate()
	$OpenOffice/Shell/LooseWindow.add_child(accident)
	(accident.get_node("Sabotage") as Sabotage).perform(self)
	var first := _add_person(looks[0], Vector3(-6.4, 0, -0.6))
	await _visit(first)
	await PeopleEvents.person_died
	await _wait(9.0)
	var spill: Spill = preload("res://accidents/shared/spill.tscn").instantiate()
	spill.position = PUDDLE
	spill.radius = 0.35
	add_child(spill)
	spill.add_trait(Traits.Type.SLIPPERY)
	_visit(_add_person(looks[1], Vector3(-6.4, 0, 0.4)))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _visit(person: Person) -> void:
	_spot.claim(person)
	person.walk_to(_spot.global_position)
	await person.arrived
	person.face(_spot.global_rotation.y)


func _add_person(appearance: Appearance, at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.appearance = appearance
	person.position = at
	add_child(person)
	return person


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
