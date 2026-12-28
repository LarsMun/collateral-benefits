class_name Sabotage
extends Node3D
## Iets wat de speler met zijn potlood kan saboteren. Verandert eigenschappen
## van een voorwerp, zet een ongeval op scherp, of allebei.

signal performed
signal restored

## Code van de tekst voor de speler, zie text/*.csv.
@export var label: String = "ACTION_SABOTAGE"
## Zo lang ben je bezig, en dus te betrappen.
@export var work_time: float = 1.0
@export var target: Reactive
@export var adds: Array[Traits.Type] = []
@export var accident: Accident
## Voorwerpen die de speler hiervoor bij zich moet hebben, zie Items.
@export var needs: Array[StringName] = []

var is_done: bool = false


func _ready() -> void:
	add_to_group("sabotages")


func can_perform() -> bool:
	return not is_done and (accident == null or accident.phase != Accident.Phase.DONE)


## Mag deze speler er nu mee beginnen? Subklassen stellen hier eigen eisen aan,
## bijvoorbeeld dat hij achter iemand staat.
func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and blocked_reason(actor).is_empty()


## Wat er nog in de weg staat, al vertaald, voor achter de prompt. Leeg als hij kan beginnen.
func blocked_reason(actor: Node3D) -> String:
	var item := missing_item(actor)
	return "" if item == &"" else Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(item)})


func is_missing_item(actor: Node3D) -> bool:
	return missing_item(actor) != &""


## Het eerste voorwerp dat nog ontbreekt, of leeg.
func missing_item(actor: Node3D) -> StringName:
	for item in needs:
		if not Items.of(actor).has(item):
			return item
	return &""


## Mag iedereen dit zien? Dan is het geen sabotage en let niemand erop.
func is_innocent() -> bool:
	return false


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
