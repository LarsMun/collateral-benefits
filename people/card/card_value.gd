@tool
class_name CardValue
extends Resource
## One filled-in field of an NpcCard: a number from 0 to 10, or random between a
## minimum and a maximum. A field without a CardValue is empty and takes the value
## of the layer above; that is something else than 0.

## Draw a number between minimum and maximum instead of a fixed one.
@export var random: bool = false:
	set(on):
		random = on
		notify_property_list_changed()
## The fixed number, 0 to 10.
@export_range(0, 10) var value: int = 0
## Lowest number a random field can get.
@export_range(0, 10) var minimum: int = 0
## Highest number a random field can get.
@export_range(0, 10) var maximum: int = 10


static func fixed(number: int) -> CardValue:
	var made := CardValue.new()
	made.value = number
	return made


static func between(low: int, high: int) -> CardValue:
	var made := CardValue.new()
	made.random = true
	made.minimum = low
	made.maximum = high
	return made


## The number for this field. A random field draws from `seed` and the field's
## name only, so the same seed always gives the same number, whatever other
## fields the card has.
func number(field: StringName, seed: int) -> int:
	if not random:
		return clampi(value, 0, 10)
	var low := clampi(mini(minimum, maximum), 0, 10)
	var high := clampi(maxi(minimum, maximum), 0, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s" % [seed, field]).hash()
	return rng.randi_range(low, high)


## Shows only what counts: the fixed number, or the minimum and maximum.
func _validate_property(property: Dictionary) -> void:
	var name: String = property.name
	if (name == "value" and random) or (name in ["minimum", "maximum"] and not random):
		property.usage = PROPERTY_USAGE_NO_EDITOR
