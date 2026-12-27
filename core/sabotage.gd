class_name Sabotage
extends Node3D
## Iets wat de speler met zijn potlood kan saboteren. Verandert eigenschappen
## van een voorwerp, zet een ongeval op scherp, of allebei.

signal performed
signal restored

## Tekst voor de speler, bijvoorbeeld "gasveer losdraaien".
@export var label: String = "saboteren"
## Zo lang ben je bezig, en dus te betrappen.
@export var work_time: float = 1.0
@export var target: Reactive
@export var adds: Array[Traits.Type] = []
@export var accident: Accident

var is_done: bool = false


func _ready() -> void:
	add_to_group("sabotages")


func can_perform() -> bool:
	return not is_done and (accident == null or accident.phase != Accident.Phase.DONE)


## Voert de sabotage uit. Het wachten van work_time doet de speler zelf.
func perform(actor: Node3D) -> bool:
	if not can_perform():
		return false
	is_done = true
	if target:
		for type in adds:
			target.add_trait(type)
	if accident:
		accident.arm()
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	return true


## Maakt de sabotage ongedaan, bijvoorbeeld door een regelneef.
func restore() -> void:
	if not is_done:
		return
	is_done = false
	if target:
		for type in adds:
			target.remove_trait(type)
	if accident:
		accident.disarm()
	restored.emit()
	Events.sabotage_restored.emit(self)
