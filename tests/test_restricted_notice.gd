extends TestCase
## The HUD shows a notice while the player is in a restricted area of the office.

const LEVEL := preload("res://office/play_office.tscn")


func test_hud_shows_the_restricted_area_notice() -> void:
	var level: Node3D = LEVEL.instantiate()
	stage.add_child(level)
	await steps(5)
	var hud: OfficeHud = level.get_node("Hud")
	var notices := hud.get_children().filter(func(node: Node) -> bool: return node is RestrictedNotice)
	check_equal(notices.size(), 1, "the HUD has one restricted area notice")
	var areas := get_tree().get_nodes_in_group("restricted_areas")
	check(not areas.is_empty(), "the office has a restricted area")
	if notices.is_empty() or areas.is_empty():
		return
	var notice: RestrictedNotice = notices[0]
	var player: Consultant = get_tree().get_first_node_in_group("player")
	var start := player.global_position
	await steps(30)
	check(not notice.visible, "no notice outside a restricted area")

	player.global_position = ((areas[0] as RestrictedArea).room as Room).global_position + Vector3.UP * 0.1
	check(await until(func() -> bool: return notice.visible, 2.0), "notice in view inside the restricted area")

	player.global_position = start
	check(await until(func() -> bool: return not notice.visible, 2.0), "notice gone after leaving")
