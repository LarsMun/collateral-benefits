extends Node3D
## Standalone trial of the chair accident. The chair is already sabotaged; the employee
## keeps standing up and sitting down again. R starts over.

@onready var _person: Person = $Person
@onready var _workstation: Workstation = $Workstation
@onready var _accident: ChairAccident = $Workstation/ChairAccident


func _ready() -> void:
	OfficeClips.library(&"men")
	OfficeClips.library(&"women")
	($Workstation/ChairAccident/Sabotage as Sabotage).perform(self)
	_keep_sitting()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _keep_sitting() -> void:
	while true:
		await _wait(0.8)
		_person.sit_at(_workstation.occupy(), CharacterLook.Action.TYPE)
		await _wait(5.0)
		if _accident.phase != Accident.Phase.ARMED or _person.health.is_dead:
			return
		_person.is_seated = false
		_person.global_position = _workstation.to_global(Vector3(-1.1, 0.0, 1.0))
		_person.reset_physics_interpolation()
		_person.act(CharacterLook.Action.IDLE)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
