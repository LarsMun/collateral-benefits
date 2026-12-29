class_name PickUp
extends Sabotage
## Picking up a loose object to fight with. Hangs under every ThrownItem. Anyone
## may see that: picking up a mug is no crime.

@onready var _item: ThrownItem = get_parent()


func _ready() -> void:
	super()
	work_time = 0.15
	label = "ACTION_TAKE_" + String(Weapon.id_of(_item)).to_upper()


func precedence(_actor: Node3D) -> float:
	return -0.3 # clutter does not go before work


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return _item.holder == null and not _item.is_flying and not _item.is_queued_for_deletion()


func perform(actor: Node3D) -> bool:
	if not can_perform() or actor is not PlayerBody:
		return false
	(actor as PlayerBody).take_weapon(_item)
	performed.emit()
	return true
