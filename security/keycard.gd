class_name Keycard
extends Area3D
## Keycard op de grond. De speler pakt hem op door eroverheen te lopen.

enum Type { BLUE, YELLOW, RED }

const COLORS: Dictionary[Type, Color] = {
	Type.BLUE: Color(0.2, 0.5, 1.0),
	Type.YELLOW: Color(1.0, 0.8, 0.15),
	Type.RED: Color(1.0, 0.2, 0.2),
}
const NAMES: Dictionary[Type, String] = {
	Type.BLUE: "Blauwe",
	Type.YELLOW: "Gele",
	Type.RED: "Rode",
}

@export var type: Type = Type.BLUE

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[type]
	material.emission_enabled = true
	material.emission = COLORS[type]
	material.emission_energy_multiplier = 0.3
	_mesh.material_override = material
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_mesh.rotate_y(2.0 * delta)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		body.add_key(type)
		Sfx.play(self, &"pickup", global_position)
		queue_free()
