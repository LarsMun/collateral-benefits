class_name Flash
extends OmniLight3D
## Short flash of light, for muzzle flashes and impacts.


static func burst(from: Node, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var flash := Flash.new()
	flash.light_color = color
	flash.light_energy = energy
	flash.omni_range = reach
	flash.position = at
	flash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	from.get_tree().current_scene.add_child(flash)


func _ready() -> void:
	var tween := create_tween()
	tween.tween_property(self, "light_energy", 0.0, 0.09)
	tween.tween_callback(queue_free)
