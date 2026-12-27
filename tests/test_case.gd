class_name TestCase
extends Node
## Basis voor tests. Elke functie die met test_ begint wordt uitgevoerd, met een
## schone "stage" om dingen in te zetten.

var stage: Node3D
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (verwacht %s, kreeg %s)" % [message, expected, actual])


## Wacht een aantal physics-stappen.
func steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Wacht tot de voorwaarde klopt. Geeft false als het te lang duurt.
func until(condition: Callable, max_seconds: float) -> bool:
	for i in int(max_seconds * Engine.physics_ticks_per_second):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## Vloer om op te staan, voor tests met personen.
func add_floor(size: float = 20.0) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 1.0, size)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = -0.5
	body.add_child(collision)
	stage.add_child(body)
