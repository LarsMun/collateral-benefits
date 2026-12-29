class_name LevelFloor
extends Node3D
## The floor of a level: its rooms, furniture, player and camera. Group: "floor".
## Every level's floor scene has this as its script.


## Before the furniture, because some of it makes a copy of its material.
func _enter_tree() -> void:
	add_to_group("floor")
	PrintedLanguage.apply(TranslationServer.get_locale().left(2))
