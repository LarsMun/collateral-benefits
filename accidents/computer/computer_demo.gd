extends Node3D
## Test setup for the computer accident. R starts over.

const PERSON := preload("res://people/person.tscn")

## Puts a puddle of coffee next to the desk, with a colleague in it.
@export var with_puddle: bool = false

@onready var _desk: Workstation = $Workstation


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, 2)
	var typist := _add_person(looks[0])
	typist.sit_at(_desk.occupy(), CharacterLook.Action.TYPE)
	if with_puddle:
		var spill: Spill = preload("res://accidents/shared/spill.tscn").instantiate()
		spill.radius = 0.6
		spill.color = Color(Gore.COFFEE, 0.85)
		spill.position = Vector3(1.4, 0, 0.7)
		add_child(spill)
		var colleague := _add_person(looks[1])
		colleague.position = spill.position
		colleague.rotation.y = PI / 2.0
		colleague.act(CharacterLook.Action.DRINK)
	var sabotage: Sabotage = _desk.get_node("ComputerAccident/Sabotage")
	sabotage.perform(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _add_person(appearance: Appearance) -> Person:
	var person: Person = PERSON.instantiate()
	person.appearance = appearance
	add_child(person)
	return person
