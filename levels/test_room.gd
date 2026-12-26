extends Node3D

@onready var player: Player = $Player
@onready var health_label: Label = $HUD/HealthLabel


func _ready() -> void:
	player.health.damaged.connect(_update_health.unbind(1))
	player.health.died.connect(_restart)
	_update_health()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()


func _update_health() -> void:
	health_label.text = "Health: %d" % ceili(player.health.current)


func _restart() -> void:
	get_tree().reload_current_scene.call_deferred()
