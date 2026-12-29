class_name ChairSabotage
extends Sabotage
## Swapping the gas spring. Only possible when the whole room is empty, and afterwards
## the rejected spring is used up. The wrench stays.

const PART := &"gas_spring"


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	if reason.is_empty() and not is_deserted(self):
		return Texts.one("BLOCKED_COLLEAGUES")
	return reason


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	if actor != null:
		Items.of(actor).remove(PART)
	return true


## Is there nobody in the room of `place` who could notice anything?
static func is_deserted(place: Node3D) -> bool:
	var room := OfficeRoom.at(place.get_tree(), place.global_position)
	if room == null:
		return true
	for person: Person in place.get_tree().get_nodes_in_group("staff"):
		if not person.is_helpless() and not person.is_hidden and room.contains(person.global_position):
			return false
	return true
