extends TestCase
## The whole floor: rooms, spots, furniture, lamps, and whether everyone can get
## everywhere.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const ROOMS := ["ROOM_OPEN_OFFICE", "ROOM_MEETING", "ROOM_BALCONY", "ROOM_SERVER",
		"ROOM_SECURITY", "ROOM_COPY", "ROOM_TOILETS", "ROOM_CANTEEN", "ROOM_WORKSHOP"]
const COUNTS := {
	Spot.Kind.DESK: 10, Spot.Kind.WINDOW: 3, Spot.Kind.MEETING: 4, Spot.Kind.SMOKE: 3,
	Spot.Kind.SERVER: 2, Spot.Kind.GUARD: 2, Spot.Kind.COPIER: 1, Spot.Kind.TOILET: 3,
	Spot.Kind.COFFEE: 1, Spot.Kind.LUNCH: 4, Spot.Kind.CAKE: 2, Spot.Kind.CLEANING: 1,
	Spot.Kind.LIFT: 1, Spot.Kind.WORKSHOP: 1, Spot.Kind.WORKSHOP_BREAK: 1,
}
const MAX_LIGHTS := 24
const MAX_SHADOWS := 4

var _level: Node3D


func _load() -> void:
	_level = FLOOR.instantiate()
	stage.add_child(_level)
	var ready := await until(func() -> bool: return _path(_lift(), _spots(Spot.Kind.DESK)[0].global_position).size() > 1, 10.0)
	check(ready, "walk routes are computed")


func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var region: NavigationRegion3D = _level.get_node("Navigation")
	return NavigationServer3D.map_get_path(region.get_navigation_map(), from, to, true)


func _spots(kind: Spot.Kind) -> Array[Spot]:
	return Spot.of_kind(get_tree(), kind)


func _lift() -> Vector3:
	return _spots(Spot.Kind.LIFT)[0].global_position


## Walks from spot to spot along a route. Returns the spots that failed.
func _walk_all(steer: Callable, body: Node3D) -> PackedStringArray:
	var missed: PackedStringArray = []
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		steer.call(spot.global_position)
		var there := await until(func() -> bool:
			return Vector2(body.global_position.x - spot.global_position.x,
					body.global_position.z - spot.global_position.z).length() < 0.4, 40.0)
		if not there:
			missed.append("%s/%s (stands at %s)" % [spot.get_parent().name, spot.name, body.global_position])
	return missed


func test_all_rooms_and_spots_are_there() -> void:
	await _load()
	var names := []
	for room: Room in get_tree().get_nodes_in_group("rooms"):
		names.append(room.display_name)
		for spot in room.spots():
			check(room.contains(spot.global_position), "%s lies in %s" % [spot.name, room.name])
	names.sort()
	var wanted := ROOMS.duplicate()
	wanted.sort()
	check_equal(names, wanted, "rooms")
	for kind: Spot.Kind in COUNTS:
		check_equal(_spots(kind).size(), COUNTS[kind], "number of spots %s" % Spot.Kind.keys()[kind])


## The edge of a room runs through the middle of the walls.
func test_rooms_fit_the_walls() -> void:
	await _load()
	var space := _level.get_world_3d().direct_space_state
	for room: Room in get_tree().get_nodes_in_group("rooms"):
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var half := room.size.x / 2.0 if side.x != 0.0 else room.size.y / 2.0
			var along := Vector3(side.z, 0.0, side.x)
			var hit := false
			for shift: float in [-2.2, 0.0, 2.2]:
				var from := room.global_position + along * shift + Vector3.UP * 0.9
				var query := PhysicsRayQueryParameters3D.create(from + side * (half - 0.3), from + side * (half + 0.1), 1)
				hit = hit or not space.intersect_ray(query).is_empty()
			check(hit, "%s has no wall on its edge towards %s" % [room.name, side])


func test_every_spot_is_reachable_from_the_lift() -> void:
	await _load()
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		var path := _path(_lift(), spot.global_position)
		var end := path[-1] if path.size() > 0 else Vector3.INF
		end.y = spot.global_position.y
		check(end.distance_to(spot.global_position) < 0.3,
				"%s/%s unreachable, path stops at %s" % [spot.get_parent().name, spot.name, end])


## A plant or pillar may not block any side of the loop.
func test_corridor_is_a_loop() -> void:
	await _load()
	var corners: Array[Vector3] = [Vector3(-10.8, 0, -4.7), Vector3(10.8, 0, -4.7), Vector3(10.8, 0, 4.7), Vector3(-10.8, 0, 4.7)]
	for i in 4:
		var from := corners[i]
		var to := corners[(i + 1) % 4]
		var path := _path(from, to)
		var length := 0.0
		for j in range(1, path.size()):
			length += path[j].distance_to(path[j - 1])
		check(length > 1.0 and length < from.distance_to(to) + 2.0, "corridor closed between %s and %s (%.1f m)" % [from, to, length])


func test_no_spot_inside_furniture() -> void:
	await _load()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 5
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		query.transform = Transform3D(Basis.IDENTITY, spot.global_position + Vector3.UP * 0.9)
		var hits := _level.get_world_3d().direct_space_state.intersect_shape(query)
		check(hits.is_empty(), "%s/%s stands in %s" % [spot.get_parent().name, spot.name,
				hits[0].collider.get_parent().name if hits else ""])


func test_every_desk_has_its_own_workstation() -> void:
	await _load()
	var stations := get_tree().get_nodes_in_group("workstations")
	check_equal(stations.size(), 10, "workstations in the group")
	var taken := {}
	for spot in _spots(Spot.Kind.DESK):
		var near := stations.filter(func(station: Workstation) -> bool:
			return station.global_position.distance_to(spot.global_position) < 1.2)
		check_equal(near.size(), 1, "workstations at %s" % spot.name)
		if near.is_empty():
			continue
		var station: Workstation = near[0]
		check(not taken.has(station), "%s already belongs to another spot" % station.name)
		taken[station] = true
		var seat := station.occupy()
		check(seat.origin.distance_to(spot.global_position) < 1.2, "chair too far from %s" % spot.name)
		check(seat.basis.z.dot(spot.global_basis.z) > 0.99, "%s does not face the desk" % spot.name)


## The seat belongs exactly on a chair, facing the table.
func test_seats_at_meeting_and_lunch() -> void:
	await _load()
	var chairs := _level.find_children("Chair?", "Node3D", true, false)
	for kind: Spot.Kind in [Spot.Kind.MEETING, Spot.Kind.LUNCH]:
		for spot in _spots(kind):
			var seat := spot.get_node_or_null("Seat") as Marker3D
			check(seat != null, "%s has no Seat" % spot.name)
			if seat == null:
				continue
			var fits := chairs.any(func(chair: Node3D) -> bool:
				return chair.global_transform.origin.distance_to(seat.global_position) < 0.02 \
						and chair.global_basis.z.dot(seat.global_basis.z) > 0.999)
			check(fits, "at %s there is no chair on the Seat" % spot.name)
			check(seat.global_position.distance_to(spot.global_position) < 1.0, "Seat far from %s" % spot.name)


func test_lamps_stay_within_budget() -> void:
	await _load()
	var lamps := _level.find_children("*", "Light3D", true, false)
	var shadows := lamps.filter(func(lamp: Light3D) -> bool: return lamp.shadow_enabled)
	check(lamps.size() <= MAX_LIGHTS, "%d lamps" % lamps.size())
	check(shadows.size() <= MAX_SHADOWS, "%d lamps with shadow" % shadows.size())


func test_parts_for_accidents_are_separate() -> void:
	await _load()
	for path: String in ["Canteen/Furniture/CoffeeMachine/WaterPipe", "Canteen/Furniture/CoffeeMachine/Hopper",
			"Canteen/Furniture/Cake/Cake", "Canteen/Furniture/Cake/Knife", "CopyRoom/Furniture/Copier/Lid/Feeder",
			"CopyRoom/Furniture/Copier/PowerCable", "Toilets/Furniture/Bucket/Suds",
			"SmokingBalcony/Furniture/LooseGrate/Grate", "OpenOffice/Interior/Shell/LooseWindow"]:
		check(_level.get_node_or_null("Rooms/" + path) != null, "%s is missing" % path)


func test_employee_walks_all_spots() -> void:
	await _load()
	var person: Person = PERSON.instantiate()
	person.walk_speed = 3.0
	stage.add_child(person)
	person.global_position = _lift()
	var missed := await _walk_all(func(goal: Vector3) -> void: person.walk_to(goal), person)
	check(missed.is_empty(), "not reached: %s" % ", ".join(missed))


## Same round with the player's body, which knows no routes.
func test_player_can_reach_all_spots() -> void:
	await _load()
	var player: Consultant = _level.get_node("Player")
	player.set_physics_process(false)
	var route := {"points": PackedVector3Array(), "at": 0}
	var step := func() -> void:
		if route.at >= route.points.size():
			player.velocity = Vector3.ZERO
			return
		var offset: Vector3 = route.points[route.at] - player.global_position
		offset.y = 0.0
		if offset.length() < 0.15:
			route.at += 1
		player.velocity = offset.normalized() * player.speed + Vector3.DOWN
		player.move_and_slide()
	get_tree().physics_frame.connect(step)
	var missed := await _walk_all(func(goal: Vector3) -> void:
		route.points = _path(player.global_position, goal)
		route.at = 0, player)
	get_tree().physics_frame.disconnect(step)
	check(missed.is_empty(), "not reached: %s" % ", ".join(missed))
