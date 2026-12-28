extends TestCase
## Looproutes moeten er altijd zijn, ook als een level meteen na een ander laadt.

const LEVELS := ["res://office/office_floor.tscn", "res://levels/room_3_conveyor.tscn",
		"res://levels/room_4_coffee.tscn"]


func test_looproutes_na_elke_keer_laden() -> void:
	for round_number in 12:
		var level: Node3D = load(LEVELS[round_number % LEVELS.size()]).instantiate()
		level.set_script(null) # alleen de ruimte, niet de spelregels
		stage.add_child(level)
		var walker: Node3D = level.get_node_or_null("Player")
		if level.has_node("Guard"):
			walker = level.get_node("Guard")
		var region: NavigationRegion3D = level.get_node("Navigation")
		var found := await until(func() -> bool:
			if NavigationServer3D.map_get_iteration_id(region.get_navigation_map()) == 0:
				return false # nog niets te vragen
			var near := NavigationServer3D.map_get_closest_point(
					region.get_navigation_map(), walker.global_position)
			return near.distance_to(walker.global_position) < 0.8, 5.0)
		check(found, "geen vloer onder personeel in %s, ronde %d" % [level.name, round_number])
		level.queue_free()
		await steps(1 + round_number % 3)
