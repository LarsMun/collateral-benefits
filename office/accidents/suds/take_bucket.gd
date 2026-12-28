class_name TakeBucket
extends Sabotage
## De emmer van de schoonmaker meenemen. Hoort onder een SudsBucket.

@onready var _suds: SudsBucket = get_parent()


func can_perform() -> bool:
	return _suds.state == SudsBucket.State.FULL


func blocked_reason(_actor: Node3D) -> String:
	return Texts.one("BLOCKED_BUCKET_IN_USE") if _suds.is_pulled() else ""


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	_suds.take(actor)
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true
