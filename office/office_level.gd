extends Node3D
## De kantoorverdieping. De ruimtes staan in office/floor/, de kantoortuin in
## office/open_office.tscn.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()
