extends TestCase
## Borden, schermen en papieren in het kantoor volgen de gekozen taal.

const FLOOR := preload("res://office/office_floor.tscn")
const ACCIDENTS := ["cake/cake_accident", "chair/chair_accident", "coffee/coffee_accident",
	"computer/computer_accident", "copier/copier_accident", "suds/suds_bucket", "window/window_accident"]
const MESHES: Dictionary[String, String] = {"flip_over": "floor_prints", "monitor_wall": "floor_prints",
	"whiteboard_board": "whiteboard", "computer_screen": "screen", "notice_board": "prints"}


func _level() -> Node3D:
	var level: Node3D = FLOOR.instantiate()
	stage.add_child(level)
	return level


## Terug naar de standaard voor de tests hierna.
func _reset() -> void:
	TranslationServer.set_locale("en")
	PrintedLanguage.apply("en")


## Elke Label3D in het level is een code, en in het Engels niet breder of hoger
## dan zijn bord.
func test_borden_zijn_vertaald_en_passen() -> void:
	var level: Node3D = _level()
	await steps(2)
	var labels := level.find_children("*", "Label3D", true, false)
	check(labels.size() > 50, "%d borden" % labels.size())
	for language in ["en", "nl"]:
		TranslationServer.set_locale(language)
		await steps(2)
		for label: Label3D in labels:
			if not label.text.is_valid_int():
				check(Texts.has(label.text), "geen code: %s bij %s" % [label.text, level.get_path_to(label)])
				check(label.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED, "%s vertaalt" % label.text)
			var board := label.get_parent().get_node_or_null("Board") as MeshInstance3D
			if board != null:
				var text_size := label.get_aabb().size
				var board_size := board.get_aabb().size
				check(text_size.x <= board_size.x and text_size.y <= board_size.y,
						"%s (%s): %s past niet op %s" % [label.text, language, text_size, board_size])
	_reset()


func test_ruimtes_en_sabotages_zijn_codes() -> void:
	var level: Node3D = _level()
	await steps(1)
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		check(Texts.has(room.display_name), "ruimte %s" % room.display_name)
	for sabotage: Sabotage in level.find_children("*", "Sabotage", true, false):
		if not sabotage is StashBody:
			check(Texts.has(sabotage.label), "sabotage %s" % sabotage.label)
	for name: String in ACCIDENTS:
		var before := Node.get_orphan_node_ids()
		var scene := (load("res://office/accidents/%s.tscn" % name) as PackedScene).instantiate()
		var found := scene.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is Sabotage)
		check(not found.is_empty(), "%s heeft een sabotage" % name)
		for sabotage: Sabotage in found:
			check(Texts.has(sabotage.label), "%s: %s" % [name, sabotage.label])
		free_unused(scene, before)


func test_plaatjes_volgen_de_taal() -> void:
	for language: String in ["nl", "en", "nl"]:
		TranslationServer.set_locale(language)
		var level: Node3D = FLOOR.instantiate()
		stage.add_child(level)
		for mesh_name in MESHES:
			var mesh: Mesh = load("res://office/furniture/meshes/%s.res" % mesh_name)
			var wanted := "res://office/furniture/textures/%s%s.png" % [MESHES[mesh_name], "_nl" if language == "nl" else ""]
			var paths: Array[String] = []
			for i in mesh.get_surface_count():
				var material := mesh.surface_get_material(i) as StandardMaterial3D
				if material != null:
					for texture: Texture2D in [material.albedo_texture, material.emission_texture]:
						if texture != null:
							paths.append(texture.resource_path)
			check(paths.has(wanted), "%s in %s: %s" % [mesh_name, language, paths])
		level.free()
	_reset()
