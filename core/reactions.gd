extends Node
## Lets properties react to each other (autoload "Reactions"). Only recalculates
## when something changes. New reaction? Add it in _update().

var _dirty: bool = false


func request_update() -> void:
	_dirty = true


func _physics_process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		_update()


func _update() -> void:
	_spread_power()


## Power flows from every source through everything that conducts and touches.
func _spread_power() -> void:
	var reached: Dictionary[Reactive, bool] = {}
	var queue: Array[Reactive] = []
	var all: Array[Reactive] = []
	for node: Reactive in get_tree().get_nodes_in_group("reactive"):
		all.append(node)
		if node.owns_trait(Traits.Type.POWERED):
			queue.append(node)

	while not queue.is_empty():
		var current: Reactive = queue.pop_back()
		for other in current.neighbours():
			if other.is_conductor() and not reached.has(other):
				reached[other] = true
				queue.append(other)

	for node in all:
		node.set_receives_power(reached.has(node))
