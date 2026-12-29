class_name Health
extends Node
## Levenspunten als los component. Hang dit als child-node "Health" onder
## alles wat kapot kan: speler, krat, vat, straks ook vijanden en deuren.

signal damaged(amount: float)
signal died

@export var max_health: float = 100.0

var current: float
var is_dead: bool = false
## Oorzaak van de laatste schade, bijvoorbeeld &"coffee" of &"window".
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


## Geeft het Health-component van een node terug, of null als het er geen heeft.
static func of(node: Node) -> Health:
	return node.get_node_or_null("Health") as Health
