class_name Sabotage
extends Node3D
## Something the player can sabotage with his pencil. Changes properties
## of an object, arms an accident, or both.

signal performed
signal restored

## Code of the text for the player, see text/*.csv.
@export var label: String = "ACTION_SABOTAGE"
## This is how long you are busy, and so can be caught.
@export var work_time: float = 1.0
@export var target: Reactive
@export var adds: Array[Traits.Type] = []
@export var accident: Accident
## Items the player must carry for this, see Items.
@export var needs: Array[StringName] = []

var is_done: bool = false


func _ready() -> void:
	add_to_group("sabotages")


func can_perform() -> bool:
	return not is_done and (accident == null or accident.phase != Accident.Phase.DONE)


## May this player start on it now? Subclasses set their own requirements here,
## for example that he stands behind someone.
func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and blocked_reason(actor).is_empty()


## What is still in the way, already translated, to go after the prompt. Empty if he can start.
func blocked_reason(actor: Node3D) -> String:
	var item := missing_item(actor)
	return "" if item == &"" else Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(item)})


func is_missing_item(actor: Node3D) -> bool:
	return missing_item(actor) != &""


## The first item still missing, or empty.
func missing_item(actor: Node3D) -> StringName:
	for item in needs:
		if not Items.of(actor).has(item):
			return item
	return &""


## May everyone see this? Then it is no sabotage and nobody pays attention.
func is_innocent() -> bool:
	return false


## How much sooner this goes than others near the player, in metres: the pencil
## picks the nearest sabotage minus this. Negative for clutter that waits.
func precedence(_actor: Node3D) -> float:
	return 0.0


## Is this violence against a person? Witnesses and fighters react to it as an attack.
func is_violent() -> bool:
	return false


## Performs the sabotage. The player does the waiting for work_time himself.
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


## Undoes the sabotage, for example by a stickler.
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
