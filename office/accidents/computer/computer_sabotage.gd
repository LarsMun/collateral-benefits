class_name ComputerSabotage
extends Sabotage
## De kabel strippen. Kan alleen aan een losgekoppelde werkplek waar niemand zit,
## zie PatchPanel. Collega's in de ruimte houden niets tegen; gezien worden is
## het risico.


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	var computer := accident as ComputerAccident
	if not reason.is_empty() or computer == null:
		return reason
	if computer.is_powered:
		return Texts.one("BLOCKED_LIVE")
	return Texts.one("BLOCKED_OCCUPIED") if computer.is_occupied() else ""
