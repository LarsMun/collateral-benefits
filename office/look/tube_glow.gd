extends MeshInstance3D
## Makes a fluorescent tube flicker along with the lamp it belongs to.

@export var light: Light3D

var _full_light: float
var _full_glow: float
var _material: StandardMaterial3D


func _ready() -> void:
	_full_light = light.light_energy
	_material = get_active_material(0).duplicate()
	_full_glow = _material.emission_energy_multiplier
	material_override = _material


func _process(_delta: float) -> void:
	_material.emission_energy_multiplier = _full_glow * light.light_energy / _full_light
