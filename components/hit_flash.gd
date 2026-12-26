class_name HitFlash
extends Node
## Laat een mesh kort wit oplichten als het Health-component ernaast schade krijgt.

@export var mesh: MeshInstance3D

var _material := StandardMaterial3D.new()


func _ready() -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(1, 1, 1, 0)
	mesh.material_overlay = _material
	Health.of(get_parent()).damaged.connect(_flash.unbind(1))


func _flash() -> void:
	_material.albedo_color.a = 0.8
	create_tween().tween_property(_material, "albedo_color:a", 0.0, 0.12)
