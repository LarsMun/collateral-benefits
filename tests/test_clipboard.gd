extends TestCase
## Klembord en HUD.

const FLOOR := preload("res://office/office_floor.tscn")
const PLAYER := preload("res://people/consultant.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")
const HUD := preload("res://ui/office_hud.tscn")


class FakeAssignment:
	extends Node
	var dossier: Resource


func _open_clipboard() -> Clipboard:
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	clipboard.dossier_page_path = "res://bestaat/niet.tscn"
	stage.add_child(clipboard)
	return clipboard


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await steps(2)


func test_openen_tabbladen_en_sluiten() -> void:
	add_floor()
	stage.add_child(PLAYER.instantiate())
	var clipboard := _open_clipboard()
	await steps(2)
	await _key(KEY_2)
	check_equal(clipboard.tab, Clipboard.Tab.DOSSIER, "dicht: cijfers doen niets")
	await _key(KEY_TAB)
	check(clipboard.is_open, "tab opent")
	check(not get_tree().paused, "het spel loopt door")
	check(clipboard.get_node("Board/Pages/Dossier/Empty").is_visible_in_tree(), "nog geen opdracht")
	await _key(KEY_2)
	check(clipboard.get_node("Board/Pages/Map").is_visible_in_tree(), "plattegrond")
	await _key(KEY_3)
	check(clipboard.get_node("Board/Pages/Notes").is_visible_in_tree(), "notities")
	(clipboard.get_node("Board/Tabs/Dossier") as Button).pressed.emit()
	check_equal(clipboard.tab, Clipboard.Tab.DOSSIER, "klikken werkt ook")
	await steps(40)
	var width := clipboard.get_viewport().get_visible_rect().size.x
	check(clipboard.free_width() >= width / 2.0, "linkerhelft blijft vrij")
	await _key(KEY_TAB)
	check(not clipboard.is_open, "tab sluit")
	await steps(40)
	check(not clipboard.get_node("Board").visible, "uit beeld")


func test_dossier_komt_van_de_opdracht() -> void:
	var script := GDScript.new()
	script.source_code = "extends Control\nvar shown: Variant\nfunc show_dossier(d: Variant) -> void:\n\tshown = d\n"
	script.reload()
	var page := Control.new()
	page.set_script(script)
	var scene := PackedScene.new()
	scene.pack(page)
	page.free()
	var path := "user://test_dossier_page.tscn"
	ResourceSaver.save(scene, path)

	var assignment := FakeAssignment.new()
	stage.add_child(assignment)
	assignment.add_to_group("assignment")
	var clipboard := _open_clipboard()
	clipboard.dossier_page_path = path
	clipboard.open()
	var folder := clipboard.get_node("Board/Pages/Dossier")
	check_equal(folder.get_child_count(), 1, "opdracht nog zonder dossier")
	clipboard.close()
	assignment.dossier = StaffProfile.new()
	clipboard.open()
	check_equal(folder.get_child_count(), 2, "pagina geladen")
	check(folder.get_child(1).get("shown") == assignment.dossier, "dossier getoond")
	check(not clipboard.get_node("Board/Pages/Dossier/Empty").visible, "lege tekst weg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_plattegrond_bevat_alle_ruimtes() -> void:
	stage.add_child(FLOOR.instantiate())
	var clipboard := _open_clipboard()
	clipboard.open()
	clipboard.show_tab(Clipboard.Tab.MAP)
	await steps(3)
	var map: FloorMap = clipboard.get_node("Board/Pages/Map/Drawing")
	var rects := map.room_rects()
	check_equal(rects.size(), get_tree().get_nodes_in_group("rooms").size(), "aantal ruimtes")
	check(rects.size() >= 8, "minstens acht")
	for room in rects:
		check(Rect2(Vector2.ZERO, map.size).encloses(rects[room]), "%s past op het vel" % room.display_name)
		check(rects[room].grow(0.5).has_point(map.to_paper(room.global_position)), "midden klopt")
		for other in rects:
			check(room == other or not rects[room].grow(-1).intersects(rects[other].grow(-1)),
					"%s ligt over %s" % [room.display_name, other.display_name])


func test_notities_tonen_en_afstrepen() -> void:
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	var person: Person = preload("res://people/person.tscn").instantiate()
	person.profile = StaffProfile.new()
	person.profile.display_name = "Geheim"
	person.position = Vector3(2, 0, 0)
	stage.add_child(person)
	person.add_to_group("staff")
	var clipboard := _open_clipboard()
	clipboard.open()
	clipboard.show_tab(Clipboard.Tab.NOTES)
	await steps(30)
	var list := clipboard.get_node("Board/Pages/Notes/Scroll/List")
	check_equal(list.get_child_count(), 1, "één regel")
	for label: Label in list.find_children("*", "Label", true, false):
		check(not label.text.contains("Geheim"), "geen naam verklappen")
	var cross := list.find_children("*", "Button", true, false)[1] as Button
	cross.pressed.emit()
	check_equal(player.notebook.entries[0].mark, Notebook.Mark.CLEARED, "valt af")


func test_hud() -> void:
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 5, 8)
	camera.rotation_degrees.x = -30
	stage.add_child(camera)
	var sabotage := Sabotage.new()
	sabotage.position = Vector3(1, 0, 0)
	stage.add_child(sabotage)
	var hud: OfficeHud = HUD.instantiate()
	stage.add_child(hud)
	var clipboard := _open_clipboard()
	await steps(4)
	check(hud.get_node("Prompt").visible, "prompt zichtbaar")

	get_tree().call_group("office_hud", "say", player, "Een.")
	get_tree().call_group("office_hud", "say", player, "Twee.")
	await steps(3)
	check_equal(hud.get_node("Bubbles").get_child_count(), 1, "één ballon per persoon")
	get_tree().call_group("office_hud", "announce", "Welkom.")
	get_tree().call_group("office_hud", "announce", "Tot ziens.")
	await steps(3)
	var text: Label = hud.get_node("Announcement/Margin/Line/Text")
	check_equal(text.text, "Welkom.", "eerste melding")
	await steps(240)
	check_equal(text.text, "Tot ziens.", "tweede melding")
	check_equal(hud.get_node("Bubbles").get_child_count(), 0, "ballon weg")

	clipboard.open()
	Events.player_caught.emit(null)
	await steps(3)
	check(hud.get_node("EndScreen").visible, "eindscherm")
	hud.show_end("Assessment voltooid", "AFGEHANDELD", ["Te laat."])
	var title: Label = hud.get_node("EndScreen/Center/Form/Margin/Lines/Title")
	check_equal(title.text, "Assessment onderbroken", "de eerste aanroep wint")
	check(not clipboard.is_open, "klembord dicht")
	check(not hud.get_node("Prompt").visible, "prompt weg")
