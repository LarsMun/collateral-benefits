extends Node3D
## Proefopstelling voor het zeepsop. De consultant stoot de emmer om terwijl de
## schoonmaker verderop dweilt; twee collega's lopen er nietsvermoedend langs.
## R begint opnieuw.

const PERSON := preload("res://people/person.tscn")

@onready var _bucket: SudsBucket = $Bucket/SudsBucket
@onready var _consultant: Consultant = $Consultant


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, 2)
	var cleaner := _add_person(Appearance.random(rng, Appearance.Role.CLEANER), Vector3(-0.35, 0, -1.1))
	cleaner.profile = StaffProfile.new()
	cleaner.profile.job = StaffProfile.Job.CLEANER
	cleaner.add_to_group("staff")
	cleaner.rotation.y = 0.7
	var routine := Routine.new()
	cleaner.add_child(routine)
	routine.set_physics_process(false) # de demo stuurt hem zelf
	routine.activity = Routine.CLEAN
	routine.state = Routine.State.BUSY
	cleaner.take_control(routine, 0)
	_bucket._find_cleaner()
	var walker := _add_person(looks[0], Vector3(3.3, 0, 1.0))
	var pin := _add_person(looks[1], Vector3(-1.1, 0, 1.2))
	pin.rotation.y = PI
	pin.act(CharacterLook.Action.DRINK)
	_consultant.rotation.y = PI

	await _wait(1.0)
	_consultant.look.play(CharacterLook.Action.INTERACT)
	await _wait(0.5)
	($Bucket/SudsBucket/Sabotage as Sabotage).perform(_consultant)
	await _wait(0.7)
	walker.walk_to(Vector3(-3.0, 0, 1.0))
	await _wait(8.5)
	walker.stop()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _add_person(appearance: Appearance, at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.appearance = appearance
	person.position = at
	add_child(person)
	return person


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
