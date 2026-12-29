class_name WindowSabotage
extends Sabotage
## Unscrewing the window frame. That needs a screwdriver (which stays intact), and
## nobody standing at the window: they would be looking right at it.

const CLEARANCE := 0.9


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	if not reason.is_empty():
		return reason
	if not has_screwdriver(actor):
		return Texts.one("HUD_ITEM_NEEDED", {"item": Texts.one("METHOD_SCREWDRIVER")})
	return Texts.one("BLOCKED_AT_WINDOW") if _is_watched() else ""


## In his hand or in his jacket.
static func has_screwdriver(actor: Node3D) -> bool:
	var player := actor as Consultant
	return player != null and is_instance_valid(player.fight.weapon) \
			and player.fight.weapon.kind == ThrownItem.Kind.SCREWDRIVER


func _is_watched() -> bool:
	var spot := WindowGap.nearest_spot(get_tree(), global_position)
	if spot == null:
		return false
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person and not person.is_walking and not person.is_helpless() \
				and person.global_position.distance_to(spot.global_position) < CLEARANCE:
			return true
	return false
