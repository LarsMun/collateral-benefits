class_name CoffeeSabotage
extends Sabotage
## Het ontkalkmiddel in de automaat gieten. Vraagt een jerrycan, die daarna leeg
## is, en een klepje dat openstaat (zie CoffeeFault).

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
