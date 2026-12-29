extends Node3D
## Test setup for the copier accident, in the real copy room. The
## machine is already sabotaged and the employee is copying. R starts over.

const PERSON := preload("res://people/person.tscn")

## Makes a colleague stand in a puddle by the machine.
@export var with_puddle: bool = false

@onready var _accident: CopierAccident = $Room/Furniture/Copier/CopierAccident
@onready var _spot: Spot = $Room/Copier1


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, 2)
	var victim := _add_person(looks[0], _spot.global_position)
	var routine := Routine.new()
	victim.add_child(routine)
	routine.plan([&"copier"])
	if with_puddle:
		var spill: Spill = preload("res://accidents/shared/spill.tscn").instantiate()
		spill.radius = 0.6
		spill.color = Color(Gore.COFFEE, 0.85)
		spill.position = Vector3(-1.6, 0, -1.9)
		add_child(spill)
		_add_person(looks[1], spill.position).act(CharacterLook.Action.DRINK)
	(_accident.get_node("Sabotage") as Sabotage).perform(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _add_person(appearance: Appearance, at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.appearance = appearance
	person.position = at
	person.rotation.y = PI / 2.0
	add_child(person)
	return person
