class_name StealTool
extends Sabotage
## Taking the wrench out of the toolbox that was put down.

@onready var _box: Toolbox = get_parent()


func can_perform() -> bool:
	return super() and _box.has_wrench and not _box.is_carried()


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	_box.take_wrench(actor)
	return true
