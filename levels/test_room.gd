extends Node3D

@onready var player: Player = $Player
@onready var alarm: Alarm = $Alarm
@onready var health_label: Label = $HUD/HealthLabel
@onready var alarm_label: Label = $HUD/AlarmLabel
@onready var keys_box: HBoxContainer = $HUD/Keys


func _ready() -> void:
	player.health.damaged.connect(_update_health.unbind(1))
	player.health.died.connect(_restart)
	player.keys_changed.connect(_update_keys)
	_update_health()


func _process(_delta: float) -> void:
	alarm_label.visible = alarm.active
	alarm_label.text = "ALARM %d" % ceili(alarm.time_left)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()


func _update_health() -> void:
	health_label.text = "Health: %d" % ceili(player.health.current)


func _update_keys() -> void:
	for child in keys_box.get_children():
		child.queue_free()
	for key in player.keys:
		var icon := ColorRect.new()
		icon.color = Keycard.COLORS[key]
		icon.custom_minimum_size = Vector2(36, 24)
		keys_box.add_child(icon)


func _restart() -> void:
	get_tree().reload_current_scene.call_deferred()
