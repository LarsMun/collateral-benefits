class_name OutsideLook
extends RefCounted
## Geeft voorwerpen een materiaal waarmee ze ook buiten het raam te zien blijven.
## Zie outside.gdshaderinc. Zonder dit verdwijnen ze achter het gloedvlak.

const SOLID := preload("res://office/accidents/window/outside.gdshader")
const GLASS := preload("res://office/accidents/window/outside_glass.gdshader")

const WALL_TOP := 2.95


## `frame` staat op de vloer onder het raam, met +Z naar binnen.
static func apply(root: Node, frame: Transform3D) -> void:
	var made: Dictionary[Material, ShaderMaterial] = {}
	var parts := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		parts.append(root)
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			var old := part.get_active_material(i) as BaseMaterial3D
			if old == null:
				continue
			if not made.has(old):
				made[old] = _convert(old, frame)
			part.set_surface_override_material(i, made[old])


static func _convert(old: BaseMaterial3D, frame: Transform3D) -> ShaderMaterial:
	var inward := frame.basis.z.normalized()
	var result := ShaderMaterial.new()
	result.shader = SOLID if old.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else GLASS
	result.set_shader_parameter("albedo", old.albedo_color)
	result.set_shader_parameter("roughness", old.roughness)
	result.set_shader_parameter("pane", Vector4(inward.x, inward.y, inward.z, inward.dot(frame.origin)))
	result.set_shader_parameter("top", frame.origin.y + WALL_TOP)
	return result
