extends TestCase
## Walk routes must always exist, also when a level loads right after another.

const LEVELS := ["res://office/office_floor.tscn", "res://office/open_office_demo.tscn"]


func test_walk_routes_after_every_load() -> void:
	for round_number in 8:
		var level: Node3D = load(LEVELS[round_number % LEVELS.size()]).instantiate()
		level.set_script(null) # only the space, not the game rules
		stage.add_child(level)
		var walker: Node3D = level.get_node("Player")
		var region: NavigationRegion3D = level.get_node("Navigation")
		var found := await until(func() -> bool:
			if NavigationServer3D.map_get_iteration_id(region.get_navigation_map()) == 0:
				return false # nothing to ask yet
			var near := NavigationServer3D.map_get_closest_point(
					region.get_navigation_map(), walker.global_position)
			return near.distance_to(walker.global_position) < 0.8, 5.0)
		check(found, "no floor under staff in %s, round %d" % [level.name, round_number])
		level.queue_free()
		await steps(1 + round_number % 3)
