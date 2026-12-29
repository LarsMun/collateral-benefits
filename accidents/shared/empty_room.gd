class_name EmptyRoom
extends RefCounted
## Whether a sabotage can go unnoticed: nobody awake in the room.


## Is there nobody in the room of `place` who could notice anything?
static func is_deserted(place: Node3D) -> bool:
	var room := Room.at(place.get_tree(), place.global_position)
	if room == null:
		return true
	for person: Person in place.get_tree().get_nodes_in_group("staff"):
		if not person.is_helpless() and not person.is_hidden and room.contains(person.global_position):
			return false
	return true
