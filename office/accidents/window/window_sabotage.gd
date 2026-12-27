extends Sabotage
## Kan alleen als er niemand bij het raam staat: die kijkt er recht op.

const CLEARANCE := 0.9


func can_perform() -> bool:
	return super() and not _is_watched()


func _is_watched() -> bool:
	var spot := WindowGap.nearest_spot(get_tree(), global_position)
	if spot == null:
		return false
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person and not person.is_walking and not person.health.is_dead \
				and person.global_position.distance_to(spot.global_position) < CLEARANCE:
			return true
	return false
