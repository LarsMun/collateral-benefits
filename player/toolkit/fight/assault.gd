class_name Assault
extends Sabotage
## Draagt een aanval van de speler naar de getuigen, zodat die hetzelfde
## reageren als op saboteren. Zelf doet hij niets en de speler kan hem niet kiezen.

## Waarmee hij aanvalt: &"pencil", &"clipboard" of &"thrown".
var tool: StringName
## Wie er geraakt is, of null bij een misser of tijdens het mikken.
var victim: Person


func _ready() -> void:
	pass # niet in de groep "sabotages"


func can_perform() -> bool:
	return false


## Ziet of verwacht het slachtoffer niets? Dan is één steek genoeg.
static func is_unaware(someone: Person, attacker: Vector3) -> bool:
	if someone.is_helpless():
		return true
	var offset := attacker - someone.global_position
	offset.y = 0.0
	return offset.length() > 0.05 \
			and (-someone.global_basis.z).angle_to(offset) > deg_to_rad(Watcher.SIGHT_ANGLE / 2.0)
