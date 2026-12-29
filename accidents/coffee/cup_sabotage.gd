class_name CupSabotage
extends Sabotage
## Tapping a cup and setting it out. That only makes sense once there is something in the machine.


func blocked_reason(actor: Node3D) -> String:
	var coffee := get_parent() as CoffeeAccident
	if coffee != null and coffee.phase != Accident.Phase.ARMED:
		return Texts.one("BLOCKED_PLAIN_COFFEE")
	return super(actor)
