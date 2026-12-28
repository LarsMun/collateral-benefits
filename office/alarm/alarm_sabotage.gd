class_name AlarmSabotage
extends Sabotage
## Het glaasje van een handbrandmelder intikken. Hoort onder een FireAlarm.

var alarm: FireAlarm


## Hij kan vaker: na een tijdje zit er een nieuw glaasje in.
func can_perform() -> bool:
	return true


func blocked_reason(actor: Node3D) -> String:
	if alarm != null and alarm.state != FireAlarm.State.READY:
		return Texts.one("BLOCKED_ALARM")
	return super(actor)


func perform(actor: Node3D) -> bool:
	return blocked_reason(actor).is_empty() and super(actor)
