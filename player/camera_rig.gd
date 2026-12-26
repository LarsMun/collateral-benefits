extends Node3D
## Volgt het doel met een vaste isometrische hoek. Zoom: "Size" op de Camera3D.

@export var target: Node3D
@export var follow_speed: float = 8.0


func _ready() -> void:
	global_position = target.global_position


func _process(delta: float) -> void:
	var goal := target.get_global_transform_interpolated().origin
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
