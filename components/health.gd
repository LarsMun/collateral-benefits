class_name Health
extends Node
## Hit points as a separate component. Hang this as child node "Health" under
## anything that can break: player, crate, barrel, later also enemies and doors.

signal damaged(amount: float)
signal died

@export var max_health: float = 100.0

var current: float
var is_dead: bool = false
## Cause of the last damage, for example &"coffee" or &"window".
var last_cause: StringName


func _ready() -> void:
	current = max_health


func take_damage(amount: float, cause: StringName = &"") -> void:
	if is_dead or amount <= 0.0:
		return
	last_cause = cause
	current = maxf(current - amount, 0.0)
	damaged.emit(amount)
	if current == 0.0:
		is_dead = true
		died.emit()


## Returns the Health component of a node, or null if it has none.
static func of(node: Node) -> Health:
	return node.get_node_or_null("Health") as Health
