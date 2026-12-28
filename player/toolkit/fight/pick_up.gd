class_name PickUp
extends Sabotage
## Een los voorwerp oppakken om mee te vechten. Hangt onder elk ThrownItem. Dat
## mag iedereen zien: een mok pakken is geen misdrijf.

@onready var _item: ThrownItem = get_parent()


func _ready() -> void:
	super()
	work_time = 0.15
	label = "ACTION_TAKE_" + String(Weapon.id_of(_item)).to_upper()


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return _item.holder == null and not _item.is_flying and not _item.is_queued_for_deletion()


func perform(actor: Node3D) -> bool:
	if not can_perform() or actor is not Consultant:
		return false
	(actor as Consultant).fight.take_weapon(_item)
	performed.emit()
	return true
