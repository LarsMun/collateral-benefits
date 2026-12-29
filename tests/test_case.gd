class_name TestCase
extends Node
## Basis voor tests. Elke functie die met test_ begint wordt uitgevoerd, met een
## schone "stage" om dingen in te zetten.

var stage: Node3D
var failures: PackedStringArray = []
## Hoeveel er in deze test is gecontroleerd.
var checks: int = 0


func check(condition: bool, message: String) -> void:
	checks += 1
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
	# Zonder venster loopt de speltijd sneller dan de klok, terwijl rekenwerk op de
	# achtergrond echte tijd kost. Geef pas op als allebei voorbij zijn.
	var deadline := Time.get_ticks_msec() + int(minf(max_seconds, 5.0) * 1000.0)
	var steps_left := int(max_seconds * Engine.physics_ticks_per_second)
	while steps_left > 0 or Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		steps_left -= 1
		await get_tree().physics_frame
	return condition.call()


## Ruimt een scène op die nooit in het spel is gezet. Nodes die hij zelf al had
## gemaakt maar pas in _ready aanhangt, gaan mee; `before` zijn de losse nodes
## van vóór het laden.
func free_unused(scene: Node, before: Array[int]) -> void:
	scene.free()
	for id in Node.get_orphan_node_ids():
		if not before.has(id) and is_instance_id_valid(id):
			var lost := instance_from_id(id) as Node
			if lost.get_parent() == null and not lost.has_meta(&"shared"):
				lost.free()


## Turns off the walls that sink out of the camera's way, in a level that is not
## in the tree yet. That is only looks (collisions and shadows stay the same) and
## costs about a fifth of the time of a long run. Only test_camera checks it.
func without_cutaway(level: Node) -> void:
	for path: String in ["RoomView", "Floor/RoomView"]:
		var view := level.get_node_or_null(path) as RoomView
		if view != null:
			view.cut_walls = false
			return
	check(false, "no RoomView in %s" % level.name)


## The pencil looks for something to do around the player every step, which is
## a third of the time of a full office. Tests that never press E put it away.
func pocket_pencil(player: Consultant, pocketed: bool = true) -> void:
	player.pencil.set_physics_process(not pocketed)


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
