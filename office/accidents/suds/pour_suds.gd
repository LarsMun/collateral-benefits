class_name PourSuds
extends Sabotage
## Een meegenomen emmer uitgieten, voor de voeten van wie hem draagt. De plek
## loopt voor hem uit, net binnen bereik: al het andere gaat dus voor.

const AHEAD := 1.3

@onready var _suds: SudsBucket = get_parent()


func _ready() -> void:
	super()
	top_level = true


func can_perform() -> bool:
	return _suds.state == SudsBucket.State.CARRIED


func perform(actor: Node3D) -> bool:
	if not can_perform():
		return false
	_suds.pour_out(actor)
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true


func _physics_process(_delta: float) -> void:
	if can_perform() and is_instance_valid(_suds.holder):
		global_position = _suds.holder.global_position - _suds.holder.global_basis.z * AHEAD
