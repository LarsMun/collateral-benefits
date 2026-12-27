class_name Reactive
extends Area3D
## Geeft een voorwerp of stuk vloer eigenschappen, en merkt wat ernaast ligt.
## Geef hem een CollisionShape3D die iets ruimer is dan het voorwerp.

signal traits_changed

const LAYER := 16 # physics-laag 5, "reactive"

## Eigenschappen vanaf het begin.
@export var traits: Array[Traits.Type] = []
## Geleidt stroom, ook als hij droog is. Natte dingen geleiden altijd.
@export var conducts: bool = false

var _own: Dictionary[Traits.Type, bool] = {}
var _receives_power: bool = false


func _ready() -> void:
	add_to_group("reactive")
	collision_layer = LAYER
	collision_mask |= LAYER
	for type in traits:
		_own[type] = true
	area_entered.connect(Reactions.request_update.unbind(1))
	area_exited.connect(Reactions.request_update.unbind(1))
	tree_exited.connect(Reactions.request_update)
	Reactions.request_update()


## Waar als hij de eigenschap zelf heeft, of stroom krijgt van iets ernaast.
func has_trait(type: Traits.Type) -> bool:
	return _own.has(type) or (type == Traits.Type.POWERED and _receives_power)


## Alleen de eigen eigenschappen, dus zonder ontvangen stroom.
func owns_trait(type: Traits.Type) -> bool:
	return _own.has(type)


func add_trait(type: Traits.Type) -> void:
	if not _own.has(type):
		_own[type] = true
		_changed()


func remove_trait(type: Traits.Type) -> void:
	if _own.erase(type):
		_changed()


func is_conductor() -> bool:
	return conducts or _own.has(Traits.Type.WET)


func neighbours() -> Array[Reactive]:
	var result: Array[Reactive] = []
	for area in get_overlapping_areas():
		if area is Reactive:
			result.append(area)
	return result


## Wordt aangeroepen door Reactions.
func set_receives_power(value: bool) -> void:
	if _receives_power != value:
		_receives_power = value
		traits_changed.emit()


func _changed() -> void:
	traits_changed.emit()
	Reactions.request_update()
