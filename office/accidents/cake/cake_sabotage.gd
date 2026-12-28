class_name CakeSabotage
extends Sabotage
## De taart opwaarderen. Vraagt het middel uit de werkplaats, dat daarna op is,
## en een lege kantine.

const POISON := &"rat_poison"


func _init() -> void:
	needs = [POISON]


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	if reason.is_empty() and not ChairSabotage.is_deserted(self):
		return Texts.one("BLOCKED_COLLEAGUES")
	return reason


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	if actor != null:
		Items.of(actor).remove(POISON)
	return true
