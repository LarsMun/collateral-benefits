class_name ComputerSabotage
extends Sabotage
## Stripping the cable. Only possible at a disconnected workstation where nobody sits,
## see PatchPanel. Colleagues in the room do not stop anything; being seen is
## the risk.


func blocked_reason(actor: Node3D) -> String:
	var reason := super(actor)
	var computer := accident as ComputerAccident
	if not reason.is_empty() or computer == null:
		return reason
	if computer.is_powered:
		return Texts.one("BLOCKED_LIVE")
	return Texts.one("BLOCKED_OCCUPIED") if computer.is_occupied() else ""


## Only possible briefly, so goes before the chair and the things within reach.
func precedence(actor: Node3D) -> float:
	return 1.4 if can_be_done_by(actor) else 0.0 # the reach of the pencil
