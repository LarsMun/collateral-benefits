extends Node3D
## De kantoorverdieping. De ruimtes staan in office/floor/, de kantoortuin in
## office/open_office.tscn.


## Vóór de meubels, want sommige maken een kopie van hun materiaal.
func _enter_tree() -> void:
	PrintedLanguage.apply(TranslationServer.get_locale().left(2))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()
