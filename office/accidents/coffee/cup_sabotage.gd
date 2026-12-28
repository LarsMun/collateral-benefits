class_name CupSabotage
extends Sabotage
## Een kopje tappen en klaarzetten. Dat heeft pas zin als er iets in de automaat zit.


func blocked_reason(actor: Node3D) -> String:
	var coffee := get_parent() as CoffeeAccident
	if coffee != null and coffee.phase != Accident.Phase.ARMED:
		return Texts.one("BLOCKED_PLAIN_COFFEE")
	return super(actor)
