extends TestCase
## The empty open office: is everything there, and can you get in and out?

const SHELL := preload("res://office/look/open_office_shell.tscn")
const DOORS := [1.0, 8.0]
const LOOSE_X := -6.5

var _shell: Node3D


func _load() -> void:
	_shell = SHELL.instantiate()
	stage.add_child(_shell)
	await steps(3)


## Checks whether anything of the walls is in the way.
func _blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return not _shell.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func test_parts_are_there() -> void:
	await _load()
	check(_shell.get_node_or_null("LooseWindow") != null, "LooseWindow is missing")
	var structure := _shell.get_node_or_null("Structure")
	check(structure != null and structure.is_in_group("nav_static"), "Structure belongs in nav_static")
	for wall: String in ["Floor", "WallNorth", "WallWest", "WallSouth", "WallEast"]:
		var body := structure.get_node_or_null(wall) as StaticBody3D
		check(body != null and body.collision_layer == 1, "%s does not collide on layer 1" % wall)


func test_doorways_are_clear() -> void:
	await _load()
	for x: float in DOORS:
		for side: float in [-0.95, 0.0, 0.95]:
			check(not _blocked(Vector3(x + side, 1.0, 3.0), Vector3(x + side, 1.0, 5.0)),
					"doorway at x = %s is blocked" % (x + side))
		check(_blocked(Vector3(x + 1.1, 1.0, 3.0), Vector3(x + 1.1, 1.0, 5.0)),
				"next to the door at x = %s there should be wall" % x)


func test_outer_walls_and_floor_are_closed() -> void:
	await _load()
	for x: float in [-10.5, -8.5, LOOSE_X, 0.0, 3.5, 10.5]:
		check(_blocked(Vector3(x, 1.5, -3.0), Vector3(x, 1.5, -6.0)), "north wall open at x = %s" % x)
		check(_blocked(Vector3(x, 1.0, 0.0), Vector3(x, -1.0, 0.0)), "no floor at x = %s" % x)
	check(_blocked(Vector3(-10.0, 1.0, 0.0), Vector3(-12.0, 1.0, 0.0)), "west wall open")
	check(_blocked(Vector3(10.0, 1.0, 0.0), Vector3(12.0, 1.0, 0.0)), "east wall open")


func test_without_loose_window_there_is_a_gap() -> void:
	await _load()
	_shell.get_node("LooseWindow").free()
	await steps(2)
	for x: float in [LOOSE_X - 0.8, LOOSE_X, LOOSE_X + 0.8]:
		check(not _blocked(Vector3(x, 1.5, -3.0), Vector3(x, 1.5, -6.0)), "gap blocked at x = %s" % x)


func test_lamps_stay_within_budget() -> void:
	await _load()
	var lamps := _shell.find_children("*", "Light3D", true, false)
	var with_shadow := lamps.filter(func(lamp: Light3D) -> bool: return lamp.shadow_enabled)
	check(lamps.size() <= 10, "%d lamps is too many" % lamps.size())
	check(with_shadow.size() <= 4, "%d lamps with shadow is too many" % with_shadow.size())


func test_staff_can_use_both_doors() -> void:
	await _load()
	# Corridor behind the doors, so there is somewhere to walk to.
	var corridor := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(22.0, 0.5, 4.0)
	collision.shape = shape
	collision.position = Vector3(0.0, -0.25, 6.25)
	corridor.add_child(collision)
	_shell.get_node("Structure").add_child(corridor)
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 5
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"nav_static"
	mesh.agent_height = 1.75
	mesh.agent_radius = 0.5
	mesh.agent_max_climb = 0.25
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	stage.add_child(region)
	region.bake_navigation_mesh(false)
	var map := region.get_navigation_map()
	for x: float in DOORS:
		var goal := Vector3(x, 0.0, 6.0)
		var found := await until(func() -> bool:
			var path := NavigationServer3D.map_get_path(map, Vector3(x, 0.0, -0.6), goal, true)
			return path.size() > 1 and Vector2(path[-1].x, path[-1].z).distance_to(Vector2(goal.x, goal.z)) < 0.3 \
					and _length(path) < 8.0, 5.0)
		check(found, "no walk route through the door at x = %s" % x)


func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total
