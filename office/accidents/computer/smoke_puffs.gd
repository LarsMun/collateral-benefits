class_name SmokePuffs
extends RefCounted
## Grijze rookwolkjes die opstijgen.


static func make(amount: int, size: float, lifetime: float) -> CPUParticles3D:
	var shape := GradientTexture2D.new()
	shape.gradient = Gradient.new()
	shape.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	shape.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	shape.fill = GradientTexture2D.FILL_RADIAL
	shape.fill_from = Vector2(0.5, 0.5)
	shape.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = shape
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material

	var smoke := CPUParticles3D.new()
	smoke.mesh = quad
	smoke.amount = amount
	smoke.lifetime = lifetime
	# Zonder aanloop staan de deeltjes die nog moeten komen als zwarte schijf stil.
	smoke.preprocess = lifetime
	smoke.local_coords = false
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.09
	smoke.direction = Vector3.UP
	smoke.spread = 14.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.6
	smoke.scale_amount_curve = Curve.new()
	smoke.scale_amount_curve.add_point(Vector2(0.0, 0.25))
	smoke.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	smoke.color_ramp.colors = PackedColorArray([Color(0.3, 0.32, 0.33, 0.0),
			Color(0.3, 0.32, 0.33, 0.3), Color(0.36, 0.39, 0.4, 0.0)])
	smoke.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return smoke
