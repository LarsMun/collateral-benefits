class_name TestCase
extends Node
## Base for tests. Every function that starts with test_ is run, with a
## clean "stage" to put things in.

var stage: Node3D
var failures: PackedStringArray = []
## How many checks this test made.
var checks: int = 0


## The engine errors so far in this test. Taking them means the test expected
## them, so they do not make it fail.
func take_engine_errors() -> PackedStringArray:
	var runner := get_parent()
	var catcher: ErrorCatcher = runner.get(&"catcher") if runner != null else null
	return catcher.take() if catcher != null else PackedStringArray()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])


## Waits a number of physics steps.
func steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Waits until the condition holds. Returns false if it takes too long.
func until(condition: Callable, max_seconds: float) -> bool:
	# Without a window the game time runs faster than the clock, while computing in the
	# background costs real time. Only give up once both have passed.
	var deadline := Time.get_ticks_msec() + int(minf(max_seconds, 5.0) * 1000.0)
	var steps_left := int(max_seconds * Engine.physics_ticks_per_second)
	while steps_left > 0 or Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		steps_left -= 1
		await get_tree().physics_frame
	return condition.call()


## Frees a scene that was never put in the game. Nodes it had made itself but
## only attaches in _ready go along; `before` are the stray nodes from before
## loading.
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


## Floor to stand on, for tests with people.
func add_floor(size: float = 20.0) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 1.0, size)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = -0.5
	body.add_child(collision)
	stage.add_child(body)
