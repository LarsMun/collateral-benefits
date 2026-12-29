class_name ChairSabotage
extends Sabotage
## Swapping the gas spring. Only possible when the whole room is empty, and afterwards
## the rejected spring is used up. The wrench stays.

const PART := &"gas_spring"


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	if reason.is_empty() and not EmptyRoom.is_deserted(self):
		return Texts.one("BLOCKED_COLLEAGUES")
	return reason


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	if actor != null:
		Items.of(actor).remove(PART)
	return true
