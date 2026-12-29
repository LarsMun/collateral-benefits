extends Light3D
## Lamp that flickers now and then, like a broken fluorescent tube.

@export_range(0.0, 1.0, 0.05) var min_level: float = 0.25
@export var average_pause: float = 2.5

var _full: float
var _wait: float = 1.0
var _flickers: int = 0


func _ready() -> void:
	_full = light_energy


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if _flickers > 0:
		_flickers -= 1
		light_energy = _full * randf_range(min_level, 1.0)
		_wait = randf_range(0.03, 0.12)
	else:
		light_energy = _full
		_flickers = randi_range(2, 6)
		_wait = average_pause * randf_range(0.4, 1.6)
