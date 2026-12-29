class_name Assault
extends Sabotage
## Carries an attack by the player to the witnesses, so that they react the same
## as to sabotage. It does nothing itself and the player cannot choose it.

## What he attacks with: &"pencil", &"clipboard" or &"thrown".
var tool: StringName
## Who was hit, or null for a miss or while aiming.
var victim: Person


func _ready() -> void:
	pass # not in the group "sabotages"


func can_perform() -> bool:
	return false


## Does the victim see or expect nothing? Then one stab is enough.
static func is_unaware(someone: Person, attacker: Vector3) -> bool:
	if someone.is_helpless():
		return true
	var offset := attacker - someone.global_position
	offset.y = 0.0
	return offset.length() > 0.05 \
			and (-someone.global_basis.z).angle_to(offset) > deg_to_rad(Person.SIGHT_ANGLE / 2.0)


func is_violent() -> bool:
	return true
