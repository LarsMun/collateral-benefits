class_name Assignment
extends Node
## De opdracht van deze ronde. Maakt het dossier zodra het personeel er is en
## houdt bij wie er doodgaat. Te vinden via de groep "assignment".

signal target_eliminated(cause: StringName)
## Iemand anders dan het doelwit ging dood.
signal bystander_died(person: Person, cause: StringName)

## 0 is elke keer een ander dossier.
@export var random_seed: int = 0

## Null tot het personeel er is.
var dossier: Dossier
var is_target_dead: bool = false
## Namen van wie er onbedoeld stierven.
var bystanders: Array[String] = []

var _counted: Dictionary[int, bool] = {}


# Al bij binnenkomst luisteren: het personeel kan zich in zijn _ready melden.
func _enter_tree() -> void:
	add_to_group("assignment")
	Events.staff_ready.connect(_on_staff_ready)
	Events.person_died.connect(_on_person_died)


func _exit_tree() -> void:
	Events.staff_ready.disconnect(_on_staff_ready)
	Events.person_died.disconnect(_on_person_died)


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	var rng := RandomNumberGenerator.new()
	if random_seed == 0:
		rng.randomize()
	else:
		rng.seed = random_seed
	is_target_dead = false
	bystanders.clear()
	_counted.clear()
	dossier = Dossier.create(profiles, rng, get_tree().get_nodes_in_group("spots"))
	if dossier != null:
		Events.target_chosen.emit(dossier.target)


func _on_person_died(person: Person, cause: StringName) -> void:
	if dossier == null or _counted.has(person.get_instance_id()):
		return
	_counted[person.get_instance_id()] = true
	if person == dossier.target.person or person.profile == dossier.target:
		is_target_dead = true
		target_eliminated.emit(cause)
	else:
		bystanders.append(person.profile.display_name if person.profile else person.display_name)
		bystander_died.emit(person, cause)
