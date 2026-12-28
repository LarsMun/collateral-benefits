class_name PersonSabotage
extends Sabotage
## Iets wat de speler met een mens doet in plaats van met een voorwerp. Kan
## vaker dan één keer. Hangt onder PersonActions, dat ook de plek bijhoudt.

var actions: PersonActions
var person: Person
## Beweging van de speler tijdens het werk, zie PeopleClips. Leeg: gewoon pakken.
var clip: StringName = &""
## Tekentje als dit ook kan, maar iets anders dichterbij is. Zie de HUD.
var icon: StringName = &""
## Kan dit ook al lopend?
var while_moving: bool = false


func perform(actor: Node3D) -> bool:
	if not can_perform() or not _do(actor):
		return false
	# Niet via super: na het gevolg klopt can_perform al niet meer.
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true


## Het gevolg. Gebeurt vóór de melding, zodat het slachtoffer zelf niets ziet.
func _do(_actor: Node3D) -> bool:
	return true


func _is_busy_with_this(actor: Node3D) -> bool:
	return actor is Consultant and (actor as Consultant).pencil.current == self
