extends Node3D
## Proefopstelling voor het koffieongeval. R begint opnieuw.

const PERSON := preload("res://people/person.tscn")

## Kopje klaarzetten in plaats van de hele automaat ontkalken.
@export var only_cup: bool = false

@onready var _accident: CoffeeAccident = $CoffeeMachine/CoffeeAccident

var _queue: Array[Person] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for look in Appearance.random_group(rng, Appearance.Role.OFFICE, 1 if only_cup else 3):
		var person: Person = PERSON.instantiate()
		person.appearance = look
		person.position = Vector3(1.7 + 0.8 * _queue.size(), 0, 2.4)
		person.rotation.y = 1.0
		add_child(person)
		_queue.append(person)
	_accident.delay_range = Vector2(4, 5)
	var sabotage: Sabotage = _accident.get_node("CupSabotage" if only_cup else "DescaleSabotage")
	sabotage.perform(self)
	while not _queue.is_empty():
		await _serve(_queue.pop_front())


## Haalt koffie en loopt er een stukje mee weg.
func _serve(person: Person) -> void:
	var spot: Spot = $Coffee
	spot.claim(person)
	person.walk_to(spot.global_position)
	await person.arrived
	person.face(spot.global_rotation.y)
	person.act(CharacterLook.Action.DRINK)
	await get_tree().create_timer(6.6, false, true).timeout
	person.walk_to(Vector3(0.6, 0, 3.0))
	spot.release(person)
	await person.health.died
	await get_tree().create_timer(6.0, false, true).timeout


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()
