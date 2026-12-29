extends Node3D
## The office floor. The rooms are in office/floor/, the open office in
## office/open_office.tscn.


## Before the furniture, because some of it makes a copy of its material.
func _enter_tree() -> void:
	PrintedLanguage.apply(TranslationServer.get_locale().left(2))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()
