class_name PersonSabotage
extends Sabotage
## Something the player does to a person instead of to an object. Can be done
## more than once. Hangs under PersonActions, which also tracks the position.

var actions: PersonActions
var person: Person
## Movement of the player during the work, see PeopleClips. Empty: just grab.
var clip: StringName = &""
## Mark when this is also possible but something else is closer. See the HUD.
var icon: StringName = &""
## Can this be done while walking too?
var while_moving: bool = false


func perform(actor: Node3D) -> bool:
	if not can_perform() or not _do(actor):
		return false
	# Not via super: after the effect can_perform no longer holds.
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true


## The effect. Happens before the report, so that the victim himself sees nothing.
func _do(_actor: Node3D) -> bool:
	return true


func _is_busy_with_this(actor: Node3D) -> bool:
	return actor is Consultant and (actor as Consultant).pencil.current == self
