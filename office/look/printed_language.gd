class_name PrintedLanguage
extends Object
## Papers, signs and screens with text in the image itself. English is
## <name>.png, another language <name>_<language>.png. All furniture shares these
## materials, so setting them once at the start of the level is enough.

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
