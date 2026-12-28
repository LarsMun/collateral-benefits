class_name PrintedLanguage
extends Object
## Papieren, borden en schermen met tekst in het plaatje zelf. Engels is
## <naam>.png, een andere taal <naam>_<taal>.png. Alle meubels delen deze
## materialen, dus één keer zetten bij het begin van het level is genoeg.

const TEXTURES := "res://office/furniture/textures/"
const MATERIALS: Dictionary[StandardMaterial3D, String] = {
	preload("res://office/furniture/materials/prints.tres"): "prints",
	preload("res://office/furniture/materials/whiteboard.tres"): "whiteboard",
	preload("res://office/furniture/materials/floor_prints.tres"): "floor_prints",
	preload("res://office/furniture/materials/screen.tres"): "screen",
	preload("res://office/furniture/materials/floor_screens.tres"): "floor_prints",
}


static func apply(language: String) -> void:
	for material in MATERIALS:
		var path := "%s%s_%s.png" % [TEXTURES, MATERIALS[material], language]
		if not ResourceLoader.exists(path):
			path = "%s%s.png" % [TEXTURES, MATERIALS[material]]
		var texture: Texture2D = load(path)
		if material.emission_enabled:
			material.emission_texture = texture
		else:
			material.albedo_texture = texture
