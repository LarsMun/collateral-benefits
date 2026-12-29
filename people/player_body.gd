class_name PlayerBody
extends CharacterBody3D
## What staff may know about the player, without knowing his tools.
## The Consultant fills it in.

## His assignment has succeeded: nobody can take that away from him.
var is_untouchable: bool = false


## False if he is dead or arrested: then he does nothing any more.
func is_active() -> bool:
	return true


## Does he visibly hold a blade?
func shows_blade() -> bool:
	return false


## He picks up a loose object to fight with.
func take_weapon(_item: ThrownItem) -> void:
	pass


## Something he threw lands on someone.
func land_item(_item: ThrownItem, _victim: Person, _at: Vector3) -> void:
	pass
