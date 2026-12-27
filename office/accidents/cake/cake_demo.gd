extends Node3D
## Losse proef van de traktatie. De taart is al opgewaardeerd en de gasten staan
## klaar voor het vreugdemoment. R begint opnieuw.

@onready var _treat: TreatBreak = $TreatBreak


func _ready() -> void:
	$Kantine/Lights/Fixture2.hide() # hangt precies voor de gasten
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, $Guests.get_child_count())
	for i in looks.size():
		var person: Person = $Guests.get_child(i)
		person.look.apply(looks[i])
		var routine := Routine.new()
		person.add_child(routine)
		person.add_to_group("staff")
	($Kantine/Furniture/Cake/CakeAccident/Sabotage as Sabotage).perform(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


## De laatste ligt in de taart en de vreugde is afgerond.
func is_over() -> bool:
	return _treat.stage == TreatBreak.Stage.CLOSED
