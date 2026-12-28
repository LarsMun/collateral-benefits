extends Node
## Instellingen van de speler, bewaard buiten het project. Autoload "Settings".

const PATH := "user://settings.cfg"
const LANGUAGES: Dictionary[String, String] = {"en": "English", "nl": "Nederlands"}
const DEFAULT := "en"

var language: String = DEFAULT


func _enter_tree() -> void:
	var file := ConfigFile.new()
	# Zonder venster draaien de tests: die horen niet van een instelling af te hangen.
	if DisplayServer.get_name() != "headless" and file.load(PATH) == OK:
		language = file.get_value("game", "language", DEFAULT)
	if not LANGUAGES.has(language):
		language = DEFAULT
	TranslationServer.set_locale(language)


func set_language(code: String) -> void:
	language = code
	TranslationServer.set_locale(code)
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("game", "language", code)
	file.save(PATH)
