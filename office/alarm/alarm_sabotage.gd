class_name AlarmSabotage
extends Sabotage
## Tapping in the glass of a manual call point. Belongs under a FireAlarm.

var alarm: FireAlarm


## He can do it more often: after a while there is a new little glass in it.
func can_perform() -> bool:
	return true


func blocked_reason(actor: Node3D) -> String:
	if alarm != null and alarm.state != FireAlarm.State.READY:
		return Texts.one("BLOCKED_ALARM")
	return super(actor)


func perform(actor: Node3D) -> bool:
	return blocked_reason(actor).is_empty() and super(actor)
