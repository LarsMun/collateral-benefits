class_name LiftExit
extends Sabotage
## The lift as the exit. Only works once all targets are gone; the round decides
## what happens next.

const PLACE := Vector3(0, 1.1, 0.95)
const DOORS := ^"Floor/Corridor/Furniture/Lift"

var assignment: Assignment


func _ready() -> void:
	super()
	label = "ACTION_LEAVE"
	work_time = 0.7
	position = PLACE


func is_innocent() -> bool:
	return true


func blocked_reason(_actor: Node3D) -> String:
	var left := assignment.remaining()
	return "" if left == 0 else Texts.one("BLOCKED_TARGETS", {"count": left})


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	is_done = true
	performed.emit()
	return true


## Slides the doors open and closes them again after `hold` seconds.
static func open_doors(level: Node, hold: float = 1.8) -> void:
	var lift := level.get_node_or_null(DOORS) as Node3D
	if lift == null:
		return
	Sfx.play(level, &"door", lift.global_position, -4.0)
	for door: Node3D in [lift.get_node("DoorLeft"), lift.get_node("DoorRight")]:
		var closed := 0.49 * signf(door.position.x)
		var tween := door.create_tween()
		tween.tween_property(door, "position:x", closed * 2.1, 0.35)
		tween.tween_property(door, "position:x", closed, 0.6).set_delay(hold)
