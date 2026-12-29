extends TestCase
## Clipboard and HUD.

const FLOOR := preload("res://office/office_floor.tscn")
const PLAYER := preload("res://player/consultant.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")
const HUD := preload("res://ui/office_hud.tscn")


class FakeAssignment:
	extends Node
	var dossier: Resource


func _open_clipboard() -> Clipboard:
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	clipboard.dossier_page_path = "res://does_not/exist.tscn"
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


func test_open_tabs_and_close() -> void:
	add_floor()
	stage.add_child(PLAYER.instantiate())
	var clipboard := _open_clipboard()
	await steps(2)
	await _key(KEY_2)
	check_equal(clipboard.tab, Clipboard.Tab.DOSSIER, "closed: digits do nothing")
	await _key(KEY_TAB)
	check(clipboard.is_open, "tab opens")
	check(not get_tree().paused, "the game keeps running")
	check(clipboard.get_node("Board/Pages/Dossier/Empty").is_visible_in_tree(), "no assignment yet")
	await _key(KEY_2)
	check(clipboard.get_node("Board/Pages/Map").is_visible_in_tree(), "floor map")
	await _key(KEY_3)
	check(clipboard.get_node("Board/Pages/Notes").is_visible_in_tree(), "notes")
	(clipboard.get_node("Board/Tabs/Dossier") as Button).pressed.emit()
	check_equal(clipboard.tab, Clipboard.Tab.DOSSIER, "clicking works too")
	await steps(40)
	var width := clipboard.get_viewport().get_visible_rect().size.x
	check(clipboard.free_width() >= width / 2.0, "left half stays free")
	await _key(KEY_TAB)
	check(not clipboard.is_open, "tab closes")
	await steps(40)
	check(not clipboard.get_node("Board").visible, "out of view")


func test_dossier_comes_from_the_assignment() -> void:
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
	check_equal(folder.get_child_count(), 1, "assignment still without dossier")
	clipboard.close()
	assignment.dossier = StaffProfile.new()
	clipboard.open()
	check_equal(folder.get_child_count(), 2, "page loaded")
	check(folder.get_child(1).get("shown") == assignment.dossier, "dossier shown")
	check(not clipboard.get_node("Board/Pages/Dossier/Empty").visible, "empty text gone")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_floor_map_contains_all_rooms() -> void:
	stage.add_child(FLOOR.instantiate())
	var clipboard := _open_clipboard()
	clipboard.open()
	clipboard.show_tab(Clipboard.Tab.MAP)
	await steps(3)
	var map: FloorMap = clipboard.get_node("Board/Pages/Map/Drawing")
	var rects := map.room_rects()
	check_equal(rects.size(), get_tree().get_nodes_in_group("rooms").size(), "number of rooms")
	check(rects.size() >= 8, "at least eight")
	for room in rects:
		check(Rect2(Vector2.ZERO, map.size).encloses(rects[room]), "%s fits on the sheet" % room.display_name)
		check(rects[room].grow(0.5).has_point(map.to_paper(room.global_position)), "center is right")
		for other in rects:
			check(room == other or not rects[room].grow(-1).intersects(rects[other].grow(-1)),
					"%s overlaps %s" % [room.display_name, other.display_name])


func test_notes_show_and_cross_off() -> void:
	add_floor()
	var player: Consultant = PLAYER.instantiate()
	stage.add_child(player)
	var person: Person = preload("res://people/person.tscn").instantiate()
	person.profile = StaffProfile.new()
	person.profile.display_name = "Secret"
	person.position = Vector3(2, 0, 0)
	stage.add_child(person)
	person.add_to_group("staff")
	var clipboard := _open_clipboard()
	clipboard.open()
	clipboard.show_tab(Clipboard.Tab.NOTES)
	await steps(30)
	var list := clipboard.get_node("Board/Pages/Notes/Scroll/List")
	check_equal(list.get_child_count(), 1, "one line")
	for label: Label in list.find_children("*", "Label", true, false):
		check(not label.text.contains("Secret"), "no name given away")
	var cross := list.find_children("*", "Button", true, false)[1] as Button
	cross.pressed.emit()
	check_equal(player.notebook.entries[0].mark, Notebook.Mark.CLEARED, "is ruled out")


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
	check(hud.get_node("Prompt").visible, "prompt visible")

	get_tree().call_group("office_hud", "say", player, "One.")
	get_tree().call_group("office_hud", "say", player, "Two.")
	await steps(3)
	check_equal(hud.get_node("Bubbles").get_child_count(), 1, "one bubble per person")
	get_tree().call_group("office_hud", "announce", "Welcome.")
	get_tree().call_group("office_hud", "announce", "Goodbye.")
	await steps(3)
	var text: Label = hud.get_node("Announcement/Margin/Line/Text")
	check_equal(text.text, "Welcome.", "first message")
	await steps(240)
	check_equal(text.text, "Goodbye.", "second message")
	check_equal(hud.get_node("Bubbles").get_child_count(), 0, "bubble gone")

	clipboard.open()
	PeopleEvents.player_caught.emit(null)
	await steps(3)
	check(hud.get_node("EndScreen").visible, "end screen")
	hud.show_end("END_COMPLETE", "END_STAMP_CLOSED", ["Too late."])
	var title: Label = hud.get_node("EndScreen/Center/Form/Margin/Lines/Title")
	check_equal(title.text, "END_INTERRUPTED", "the first call wins")
	check(not clipboard.is_open, "clipboard closed")
	check(not hud.get_node("Prompt").visible, "prompt gone")
