class_name Footsteps
extends Node
## Speelt een stap per afgelegde afstand. Hang dit onder een CharacterBody3D.

@export var stride: float = 1.5
@export var volume_db: float = -8.0
@export var pitch: float = 1.0

var _walked: float = 0.0

@onready var _body: CharacterBody3D = get_parent()


func _physics_process(delta: float) -> void:
	_walked += Vector2(_body.velocity.x, _body.velocity.z).length() * delta
	if _walked >= stride:
		_walked = 0.0
		Sfx.play(self, &"step", _body.global_position, volume_db, pitch)
