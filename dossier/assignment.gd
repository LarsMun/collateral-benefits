class_name Assignment
extends Node
## The assignment of this round. Makes the dossiers as soon as the staff is there and
## keeps track of who dies. Found through the group "assignment".

signal target_eliminated(person: Person, cause: StringName)
## All targets are dead.
signal completed
## Someone other than a target died.
signal bystander_died(person: Person, cause: StringName)

## 0 is a different dossier every time.
@export var random_seed: int = 0
## This many targets; -1 is what Career prescribes, Career.EVERYONE everyone.
@export var target_count: int = -1

## One per target. Empty if everyone has to go: then there is nothing to recognise.
var dossiers: Array[Dossier] = []
var targets: Array[StaffProfile] = []
## The first dossier whose target is still alive, otherwise the last. Null
## until the staff is there, and when everyone has to go.
var dossier: Dossier:
	get:
		for candidate in dossiers:
			if not is_done(candidate.target):
				return candidate
		return null if dossiers.is_empty() else dossiers[-1]
var is_target_dead: bool:
	get:
		return not targets.is_empty() and remaining() == 0
## Names of those who died unintentionally.
var bystanders: Array[String] = []

var _counted: Dictionary[int, bool] = {}
var _done: Dictionary[StaffProfile, bool] = {}


# Listen from entering the tree: staff can report in their _ready.
func _enter_tree() -> void:
	add_to_group("assignment")
	PeopleEvents.staff_ready.connect(_on_staff_ready)
	PeopleEvents.person_died.connect(_on_person_died)


func _exit_tree() -> void:
	PeopleEvents.staff_ready.disconnect(_on_staff_ready)
	PeopleEvents.person_died.disconnect(_on_person_died)


func is_everyone() -> bool:
	return not targets.is_empty() and dossiers.is_empty()


func is_done(target: StaffProfile) -> bool:
	return _done.has(target)


## This many targets are still alive.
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
		PeopleEvents.target_chosen.emit(target)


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
