class_name RoundSetup
extends Node
## Builds the round on what is in the level, once the staff is there: equips
## everyone, hangs the accidents on their furniture, makes their plans and takes
## down every accident whose plan cannot be made. Puts up the lift exit.

## Someone took the lift.
signal exit_taken

## Accidents on every workstation, by the cause of their plan.
const ON_DESKS: Dictionary[StringName, PackedScene] = {
	&"office_chair": preload("res://accidents/chair/chair_accident.tscn"),
	&"computer": preload("res://accidents/computer/computer_accident.tscn"),
}
## Accidents on a kind of furniture: the furniture's group, the cause of the
## plan and the scene. Every piece of furniture in that group gets one; none in
## the level, no accident.
const ON_FURNITURE: Dictionary[StringName, Array] = {
	&"loose_windows": [&"window", preload("res://accidents/window/window_accident.tscn")],
	&"copiers": [&"copier", preload("res://accidents/copier/copier_accident.tscn")],
	&"coffee_machines": [&"coffee", preload("res://accidents/coffee/coffee_accident.tscn")],
	&"cakes": [&"cake", preload("res://accidents/cake/cake_accident.tscn")],
	&"cleaning_buckets": [&"suds", preload("res://accidents/suds/suds_bucket.tscn")],
}

## Every accident the game has, by the cause of its plan, in the order of the plans.
const ALL_ACCIDENTS: Array[StringName] = [&"office_chair", &"computer", &"window", &"copier", &"suds", &"cake", &"coffee"]

var assignment: Assignment
## Which accidents take part, by cause; the level chooses. One whose furniture is
## missing does not take part either.
var accidents: Array[StringName] = ALL_ACCIDENTS.duplicate()
## The level the round is played in.
var level: Node
## Off for tests that set up one accident themselves.
var with_furniture_accidents: bool = true
## The plans of this round, from the moment the staff is there.
var plans: Array[AccidentPlan] = []


func _enter_tree() -> void:
	PeopleEvents.staff_ready.connect(_on_staff_ready)


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	var nerves := Nerves.new()
	nerves.name = "Nerves"
	get_parent().add_child(nerves)
	for profile in profiles:
		equip(profile.person)
		if profile.role.mops_blood:
			BloodDuty.attach_to(profile.person)
	var backup := Reinforcements.new()
	backup.name = "Reinforcements"
	backup.arrived.connect(_on_backup_arrived)
	get_parent().add_child(backup)
	# What was hung per cause, to take it away again if its plan cannot be made.
	var hung: Dictionary[StringName, Array] = {}
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		for cause in ON_DESKS:
			if cause in accidents:
				hung.get_or_add(cause, []).append(_hang(ON_DESKS[cause], desk))
	if with_furniture_accidents:
		for group in ON_FURNITURE:
			if not ON_FURNITURE[group][0] in accidents:
				continue
			for furniture in get_tree().get_nodes_in_group(group):
				hung.get_or_add(ON_FURNITURE[group][0], []).append(_hang(ON_FURNITURE[group][1], furniture))
		get_parent().add_child(TreatBreak.new())
	for treat: TreatBreak in get_tree().get_nodes_in_group("treat_break"):
		treat.target_of = _current_target
	# Below the floor, so the reporters fade along with their wall.
	var floor := get_tree().get_first_node_in_group("floor")
	(floor if floor != null else level).add_child(FireAlarm.new())
	get_parent().add_child(Crowd.new())
	if with_furniture_accidents:
		get_parent().add_child(LooseWeapons.new())
	# Only with a server room: that is where the owner goes to look.
	if not Spot.of_kind(get_tree(), Spot.Kind.SERVER).is_empty():
		PatchPanel.place(level)
	_start_plans()
	_take_down(hung)
	var exit := LiftExit.new()
	exit.name = "LiftExit"
	exit.targets_left = assignment.remaining
	exit.performed.connect(exit_taken.emit)
	level.add_child(exit)
	RoundState.announce(self, "ROUND_WELCOME_ALL" if assignment.is_everyone() else "ROUND_WELCOME" \
			if assignment.targets.size() == 1 else "ROUND_WELCOME_MORE")


## What everyone needs to catch the player, attack him and to be dealt with.
static func equip(person: Person) -> void:
	Watcher.attach_to(person)
	PersonActions.attach_to(person)
	Fighter.attach_to(person)


## The target of the dossier on top, or null; also null once he has been freed.
func _current_target() -> Person:
	var dossier := assignment.dossier if assignment != null else null
	if dossier == null or dossier.target == null:
		return null
	var person: Variant = dossier.target.person
	return person if is_instance_valid(person) else null


func _hang(scene: PackedScene, furniture: Node) -> Node:
	var accident := scene.instantiate()
	furniture.add_child(accident)
	return accident


## An accident without a plan does not take part: no prompt, nothing armed.
func _take_down(hung: Dictionary[StringName, Array]) -> void:
	for cause in hung:
		if not plans.any(func(each: AccidentPlan) -> bool: return each.cause == cause):
			for accident: Node in hung[cause]:
				accident.free()


func _on_backup_arrived(guard: Person) -> void:
	equip(guard)
	RoundState.announce(self, "ROUND_BACKUP")


func _start_plans() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var makers: Dictionary[StringName, Callable] = {
		&"office_chair": func() -> AccidentPlan:
			return ChairPlan.create(player, get_tree().get_first_node_in_group("workstations")),
		&"computer": ComputerPlan.create.bind(player, level),
		&"window": WindowPlan.create.bind(player, level),
		&"copier": CopierPlan.create.bind(player, level),
		&"suds": SudsPlan.create.bind(player, level),
		&"cake": CakePlan.create.bind(player, level),
		&"coffee": CoffeePlan.create.bind(player, level),
	}
	var made: Array[AccidentPlan] = []
	for cause in ALL_ACCIDENTS:
		if cause in accidents:
			made.append(makers[cause].call())
	# A plan is null when its accident cannot happen in this level.
	plans.assign(made.filter(func(each: AccidentPlan) -> bool: return each != null))
	for each in plans:
		each.step_completed.connect(_on_step_completed)
		each.completed.connect(RoundState.announce.bind(self, "ROUND_PLAN_DONE"))
		get_parent().add_child(each)


func _on_step_completed(step: PlanStep) -> void:
	Sfx.play_ui(self, &"stamp", -12.0)
	RoundState.announce(self, step.comment)
