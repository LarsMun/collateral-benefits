extends Node3D
## Doet eenmalig schade aan alles met een Health-component binnen de straal.
## Muren houden de klap tegen; verder weg is minder schade.

@export var radius: float = 3.5
@export var damage: float = 120.0
@export_flags_3d_physics var hit_mask: int = 14 # player, props, enemies
@export_flags_3d_physics var blocker_mask: int = 1 # world

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	_animate()
	Sfx.play(self, &"explosion", global_position, 4.0)
	# Wacht op de physics-stap: dan is de physics-wereld veilig te bevragen.
	await get_tree().physics_frame
	_apply_damage()


func _apply_damage() -> void:
	var space := get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = hit_mask

	for hit in space.intersect_shape(query, 64):
		var body := hit.collider as Node3D
		var health := Health.of(body)
		if health == null:
			continue
		var target := body.global_position + Vector3.UP * 0.5
		var ray := PhysicsRayQueryParameters3D.create(global_position, target, blocker_mask)
		if space.intersect_ray(ray):
			continue
		var distance := global_position.distance_to(target)
		health.take_damage(damage * clampf(1.0 - distance / (radius * 1.25), 0.2, 1.0), &"explosion")


func _animate() -> void:
	var material: StandardMaterial3D = _mesh.get_active_material(0).duplicate()
	_mesh.material_override = material
	_mesh.scale = Vector3.ONE * 0.2
	var tween := create_tween().set_parallel()
	tween.tween_property(_mesh, "scale", Vector3.ONE * radius, 0.25) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.tween_property(_light, "light_energy", 0.0, 0.35)
	tween.chain().tween_callback(queue_free)
