extends Node3D
## Standalone trial of the treat. The cake is already upgraded and the guests are
## ready for the moment of joy. R starts over.

@onready var _treat: TreatBreak = $TreatBreak


func _ready() -> void:
	$Canteen/Lights/Fixture2.hide() # hangs right in front of the guests
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, $Guests.get_child_count())
	for i in looks.size():
		var person: Person = $Guests.get_child(i)
		person.look.apply(looks[i])
		var routine := Routine.new()
		person.add_child(routine)
		person.add_to_group("staff")
	($Canteen/Furniture/Cake/CakeAccident/Sabotage as Sabotage).perform(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


## The last one lies in the cake and the joy is over.
func is_over() -> bool:
	return _treat.stage == TreatBreak.Stage.CLOSED
