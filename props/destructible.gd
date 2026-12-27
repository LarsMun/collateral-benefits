class_name Destructible
extends StaticBody3D
## Object dat kapot kan. Vul "Explosion" in om het te laten ontploffen.

@export var debris_color: Color = Color(0.6, 0.45, 0.25)
@export var debris_count: int = 10
@export var explosion: PackedScene
## Korte vertraging, zodat een rij vaten na elkaar afgaat.
@export var explosion_delay: float = 0.12

@onready var health: Health = $Health


func _ready() -> void:
	health.died.connect(_on_died)


func _on_died() -> void:
	if explosion:
		await get_tree().create_timer(explosion_delay, false).timeout
		var blast: Node3D = explosion.instantiate()
		blast.position = global_position + Vector3.UP * 0.5
		get_tree().current_scene.add_child(blast)
	else:
		Sfx.play(self, &"break", global_position)
	Debris.burst(get_tree().current_scene, global_position + Vector3.UP * 0.5,
			debris_color, debris_count)
	queue_free()
