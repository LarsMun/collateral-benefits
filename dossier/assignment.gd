class_name Assignment
extends Node
## De opdracht van deze ronde. Maakt de dossiers zodra het personeel er is en
## houdt bij wie er doodgaat. Te vinden via de groep "assignment".

signal target_eliminated(person: Person, cause: StringName)
## Alle doelwitten zijn dood.
signal completed
## Iemand anders dan een doelwit ging dood.
signal bystander_died(person: Person, cause: StringName)

## 0 is elke keer een ander dossier.
@export var random_seed: int = 0
## Zoveel doelwitten; -1 is wat Career voorschrijft, Career.EVERYONE iedereen.
@export var target_count: int = -1

## Eén per doelwit. Leeg als iedereen weg moet: dan valt er niets te herkennen.
var dossiers: Array[Dossier] = []
var targets: Array[StaffProfile] = []
## Het eerste dossier waarvan het doelwit nog leeft, en anders het laatste. Null
## tot het personeel er is, en als iedereen weg moet.
var dossier: Dossier:
	get:
		for candidate in dossiers:
			if not is_done(candidate.target):
				return candidate
		return null if dossiers.is_empty() else dossiers[-1]
var is_target_dead: bool:
	get:
		return not targets.is_empty() and remaining() == 0
## Namen van wie er onbedoeld stierven.
var bystanders: Array[String] = []

var _counted: Dictionary[int, bool] = {}
var _done: Dictionary[StaffProfile, bool] = {}


# Al bij binnenkomst luisteren: het personeel kan zich in zijn _ready melden.
func _enter_tree() -> void:
	add_to_group("assignment")
	Events.staff_ready.connect(_on_staff_ready)
	Events.person_died.connect(_on_person_died)


func _exit_tree() -> void:
	Events.staff_ready.disconnect(_on_staff_ready)
	Events.person_died.disconnect(_on_person_died)


func is_everyone() -> bool:
	return not targets.is_empty() and dossiers.is_empty()


func is_done(target: StaffProfile) -> bool:
	return _done.has(target)


## Zoveel doelwitten leven er nog.
func remaining() -> int:
	return targets.size() - _done.size()


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	var rng := RandomNumberGenerator.new()
	if random_seed == 0:
		rng.randomize()
	else:
		rng.seed = random_seed
	bystanders.clear()
	_counted.clear()
	_done.clear()
	dossiers.clear()
	targets.clear()
	var wanted := Career.target_count() if target_count < 0 else target_count
	if wanted == Career.EVERYONE:
		targets.assign(profiles)
	for i in wanted:
		var made := Dossier.create(profiles, rng, get_tree().get_nodes_in_group("spots"), targets)
		if made == null:
			break
		if i > 0:
			made.wanted_cause = Texts.one("DOSSIER_CAUSE_ACCIDENT")
		dossiers.append(made)
		targets.append(made.target)
	for target in targets:
		Events.target_chosen.emit(target)


func _on_person_died(person: Person, cause: StringName) -> void:
	if targets.is_empty() or _counted.has(person.get_instance_id()):
		return
	_counted[person.get_instance_id()] = true
	for target in targets:
		if person == target.person or person.profile == target:
			_done[target] = true
			target_eliminated.emit(person, cause)
			if remaining() == 0:
				completed.emit()
			return
	bystanders.append(person.profile.display_name if person.profile else person.display_name)
	bystander_died.emit(person, cause)
