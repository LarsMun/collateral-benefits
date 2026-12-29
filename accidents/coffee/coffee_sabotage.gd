class_name CoffeeSabotage
extends Sabotage
## Pouring the descaler into the machine. Needs a jerrycan, which is empty afterwards,
## and a lid that is open (see CoffeeFault).

const DESCALER := &"descaler"


func _init() -> void:
	needs = [DESCALER]


func blocked_reason(actor: Node3D) -> String:
	var coffee := accident as CoffeeAccident
	if coffee != null and not coffee.is_flap_open:
		return Texts.one("BLOCKED_FLAP")
	return super(actor)


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	if actor != null:
		Items.of(actor).remove(DESCALER)
	return true
