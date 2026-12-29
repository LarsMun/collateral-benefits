class_name OutsideLook
extends RefCounted
## Gives objects a material that keeps them visible outside the window too.
## See outside.gdshaderinc. Without this they disappear behind the glow plane.

const SOLID := preload("res://office/accidents/window/outside.gdshader")
const GLASS := preload("res://office/accidents/window/outside_glass.gdshader")

const WALL_TOP := 2.95


## `frame` stands on the floor under the window, with +Z pointing inside.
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
