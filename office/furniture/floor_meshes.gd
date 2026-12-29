class_name FloorMeshes
extends RefCounted
## Design of the furniture in the canteen, copy room, meeting room, toilets,
## server room, security, on the smoking balcony and in the corridor. bake_floor_meshes.gd
## stores the result in meshes/. The front is +Z, except for chairs: whoever
## sits on them looks towards -Z. Surfaces "floor_shade" are soft shadows on the floor,
## because outside the open office the lamps cast no shadows.

# Cut-outs of floor_prints.png, in pixels.
const ATLAS := 1024.0
const VENDING := Rect2(0, 0, 320, 512)
const DRINKS := Rect2(320, 0, 256, 192)
const COPIER_PANEL := Rect2(320, 192, 256, 128)
const ROSTER := Rect2(320, 320, 256, 192)
const CHART := Rect2(576, 0, 448, 288)
const FLIP := Rect2(576, 288, 224, 320)
const WANTED := Rect2(800, 288, 224, 320)
const TERMINAL := Rect2(576, 608, 224, 160)
const MENU := Rect2(800, 608, 224, 224)
const COOLING := Rect2(576, 768, 224, 96)
const CAKE_TEXT := Rect2(576, 864, 224, 160)
const HANDS := Rect2(800, 832, 224, 192)


## Name of the mesh file -> function that builds it.
static func all() -> Dictionary[String, Callable]:
	return {
		"canteen_table": canteen_table,
		"bar_table": bar_table,
		"canteen_chair_teal": canteen_chair.bind("accent_teal"),
		"canteen_chair_mustard": canteen_chair.bind("accent_mustard"),
		"chair_stack": chair_stack,
		"lunch_a": lunch_a,
		"lunch_b": lunch_b,
		"kitchen_counter": kitchen_counter,
		"kitchen_wall_units": kitchen_wall_units,
		"kitchen_microwave": kitchen_microwave,
		"fridge": fridge,
		"vending_machine": vending_machine,
		"waste_station": waste_station,
		"coffee_cabinet": coffee_cabinet,
		"coffee_body": coffee_body,
		"coffee_hopper": coffee_hopper,
		"coffee_tray": coffee_tray,
		"coffee_cup": coffee_cup,
		"coffee_pipe": coffee_pipe,
		"treat_table": treat_table,
		"treat_plates": treat_plates,
		"cake_stand": cake_stand,
		"cake": cake,
		"cake_candles": cake_candles,
		"cake_knife": cake_knife,
		"garland": garland,
		"menu_board": menu_board,
		"copier_body": copier_body,
		"copier_lid": copier_lid,
		"copier_feeder": copier_feeder,
		"copier_glass": copier_glass,
		"copier_sorter": copier_sorter,
		"copier_drawer": copier_drawer,
		"copier_cable": copier_cable,
		"paper_shelf": paper_shelf,
		"paper_pallet": paper_pallet,
		"paper_stacks": paper_stacks,
		"paper_loose": paper_loose,
		"meeting_table": meeting_table,
		"meeting_clutter": meeting_clutter,
		"presentation_screen": presentation_screen,
		"flip_over": flip_over,
		"sideboard": sideboard,
		"toilet": toilet,
		"stall_partition": stall_partition,
		"stall_door": stall_door,
		"washbasins": washbasins,
		"mirrors": mirrors,
		"hand_dryer": hand_dryer,
		"cleaning_cart": cleaning_cart,
		"cleaning_mop": cleaning_mop,
		"cleaning_bucket": cleaning_bucket,
		"cleaning_suds": cleaning_suds,
		"wet_floor_sign": wet_floor_sign,
		"server_rack": server_rack,
		"server_leds": server_leds,
		"server_core": server_core,
		"server_cooling": server_cooling,
		"server_console": server_console,
		"server_cables": server_cables,
		"cable_tray": cable_tray,
		"open_floor_tile": open_floor_tile,
		"balcony_rail": balcony_rail,
		"ashtray": ashtray,
		"sand_bucket": sand_bucket,
		"bench": bench,
		"air_unit": air_unit,
		"loose_grate": loose_grate,
		"loose_grate_pit": loose_grate_pit,
		"wall_lamp": wall_lamp,
		"monitor_wall": monitor_wall,
		"guard_console": guard_console,
		"reception_desk": reception_desk,
		"reception_items": reception_items,
		"key_cabinet": key_cabinet,
		"key_cabinet_door": key_cabinet_door,
		"keys": keys,
		"notice_board": notice_board,
		"coat_stand": coat_stand,
		"lift_frame": lift_frame,
		"lift_door": lift_door,
		"display_stand": display_stand,
		"pendant_lamp": pendant_lamp,
		"door_frame": door_frame,
		"door_frame_low": door_frame_low,
		"broom_closet": broom_closet,
		"broom_closet_door": broom_closet_door,
	}


static func _shade(b: FurnitureBuilder, size: Vector2, center := Vector2.ZERO) -> void:
	b.picture("floor_shade", size * 1.35, Vector3(center.x, 0.012, center.y), Vector3(-90, 0, 0))


static func _print(b: FurnitureBuilder, size: Vector2, center: Vector3, region: Rect2,
		degrees := Vector3.ZERO, material := "floor_prints") -> void:
	b.picture(material, size, center, degrees, Rect2(region.position / ATLAS, region.size / ATLAS))


static func _old_print(b: FurnitureBuilder, size: Vector2, center: Vector3, region: Rect2,
		degrees := Vector3.ZERO) -> void:
	b.picture("prints", size, center, degrees, Rect2(region.position / 512.0, region.size / 512.0))


static func _mug(b: FurnitureBuilder, base: Vector3, material := "ceramic") -> void:
	b.lathe(material, [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.04, 0.006), Vector2(0.04, 0.09),
			Vector2(0.034, 0.09), Vector2(0.034, 0.075)], base, 12)
	b.cylinder("coffee", 0.034, 0.004, base + Vector3(0, 0.072, 0), 0.001, 12)
	b.tube(material, FurnitureBuilder.smooth([base + Vector3(0.038, 0.075, 0), base + Vector3(0.066, 0.065, 0),
			base + Vector3(0.066, 0.03, 0), base + Vector3(0.038, 0.02, 0)], 3), 0.006, 5)


# --- Canteen ---

static func canteen_table() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.9, 1.0))
	b.box("wood_edge", Vector3(1.9, 0.034, 0.9), Vector3(0, 0.722, 0), 0.012)
	b.box("frosting", Vector3(1.86, 0.01, 0.86), Vector3(0, 0.739, 0), 0.004)
	b.box("steel", Vector3(1.4, 0.05, 0.05), Vector3(0, 0.68, 0), 0.01)
	for x: float in [-0.7, 0.7]:
		b.box("steel", Vector3(0.07, 0.62, 0.09), Vector3(x, 0.37, 0), 0.015)
		b.box("steel", Vector3(0.07, 0.04, 0.74), Vector3(x, 0.045, 0), 0.014)
		b.box("steel", Vector3(0.06, 0.03, 0.7), Vector3(x, 0.69, 0), 0.01)
		for z: float in [-0.33, 0.33]:
			b.cylinder("plastic_dark", 0.035, 0.026, Vector3(x, 0, z), 0.004, 10)
	return b.build()


static func bar_table() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.9, 0.9))
	b.cylinder("wood_edge", 0.42, 0.036, Vector3(0, 1.04, 0), 0.008, 28)
	b.cylinder("frosting", 0.405, 0.008, Vector3(0, 1.073, 0), 0.003, 28)
	b.cylinder("steel", 0.035, 1.02, Vector3(0, 0.02, 0), 0.004, 12)
	b.lathe("steel", [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.27, 0.014), Vector2(0.06, 0.05), Vector2(0.03, 0.09)], Vector3.ZERO, 24)
	_mug(b, Vector3(0.12, 1.08, 0.1), "accent_teal")
	b.cylinder("frosting", 0.09, 0.008, Vector3(-0.14, 1.081, -0.05), 0.003, 16)
	b.box("cake_brown", Vector3(0.09, 0.03, 0.07), Vector3(-0.14, 1.104, -0.05), 0.01, Vector3(0, 30, 0))
	b.box("paper", Vector3(0.15, 0.004, 0.21), Vector3(-0.02, 1.083, 0.2), 0.0, Vector3(0, 20, 0))
	return b.build()


## Little bucket chair. Seat at 0.47 m, just like the office chair.
static func canteen_chair(color: String) -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.46, 0.46))
	_chair_shell(b, color)
	for x: float in [-1.0, 1.0]:
		b.tube("steel", PackedVector3Array([Vector3(x * 0.2, 0.0, -0.2), Vector3(x * 0.17, 0.43, -0.14),
				Vector3(x * 0.17, 0.43, 0.15), Vector3(x * 0.2, 0.0, 0.22)]), 0.011, 6)
	return b.build()


static func _chair_shell(b: FurnitureBuilder, color: String) -> void:
	var hollow := func(point: Vector3) -> Vector3:
		return point + Vector3(0, 1.0 * point.x * point.x - maxf(0.0, -point.z - 0.14) * 0.25, 0)
	b.cushion(color, Vector3(0.45, 0.03, 0.43), Vector3(0, 0.448, 0), 0.013, Vector3.ZERO, hollow)
	var curve := func(point: Vector3) -> Vector3:
		return point + Vector3(0, 0, -0.9 * point.x * point.x)
	b.cushion(color, Vector3(0.44, 0.34, 0.026), Vector3(0, 0.68, 0.225), 0.011, Vector3(9, 0, 0), curve)
	b.box(color, Vector3(0.2, 0.12, 0.018), Vector3(0, 0.5, 0.2), 0.006, Vector3(9, 0, 0))


static func chair_stack() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.5, 0.6))
	for i in 5:
		b.origin = FurnitureBuilder.pose(Vector3(0.01 * (i % 2), 0.085 * i, -0.03 * i), Vector3(0, [0, 2, -3, 1, 6][i], 0))
		_chair_shell(b, ["accent_teal", "accent_mustard", "accent_teal", "accent_teal", "accent_mustard"][i])
		for x: float in [-1.0, 1.0]:
			b.tube("steel", PackedVector3Array([Vector3(x * 0.2, 0.0, -0.2), Vector3(x * 0.17, 0.43, -0.14),
					Vector3(x * 0.17, 0.43, 0.15), Vector3(x * 0.2, 0.0, 0.22)]), 0.011, 5)
	return b.build()


## Tray with plate, mug and cutlery. Origin is the table top.
static func _tray(b: FurnitureBuilder, color: String, food: int) -> void:
	b.box(color, Vector3(0.42, 0.012, 0.3), Vector3(0, 0.008, 0), 0.005)
	b.box(color, Vector3(0.44, 0.02, 0.012), Vector3(0, 0.014, 0.15), 0.004)
	b.box(color, Vector3(0.44, 0.02, 0.012), Vector3(0, 0.014, -0.15), 0.004)
	b.lathe("ceramic", [Vector2(0, 0.016), Vector2(0.07, 0.016), Vector2(0.11, 0.03), Vector2(0.105, 0.033), Vector2(0.07, 0.022), Vector2(0, 0.022)], Vector3(-0.06, 0, 0.01), 20)
	if food == 0:
		b.cushion("cardboard", Vector3(0.12, 0.05, 0.075), Vector3(-0.06, 0.05, 0.02), 0.02, Vector3(0, 25, 0))
		b.box("leaf_pale", Vector3(0.125, 0.008, 0.08), Vector3(-0.06, 0.052, 0.02), 0.002, Vector3(0, 25, 0))
	else:
		for i in 2:
			b.cylinder("cake_brown", 0.018, 0.09, Vector3(-0.1 + i * 0.05, 0.04, 0.03), 0.008, 10, Vector3(0, 20, -90))
		b.cylinder("accent_mustard", 0.022, 0.012, Vector3(-0.04, 0.024, -0.05), 0.004, 10)
	b.cylinder("paper", 0.032, 0.1, Vector3(0.14, 0.014, -0.06), 0.004, 12, Vector3.ZERO, 0.04)
	b.box("chrome", Vector3(0.012, 0.004, 0.15), Vector3(0.12, 0.017, 0.07), 0.001, Vector3(0, 8, 0))
	b.box("chrome", Vector3(0.012, 0.004, 0.15), Vector3(0.15, 0.017, 0.07), 0.001)


static func lunch_a() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.origin = FurnitureBuilder.pose(Vector3(-0.02, 0, 0.22), Vector3(0, 3, 0))
	_tray(b, "accent_teal", 0)
	b.origin = FurnitureBuilder.pose(Vector3(0.03, 0, -0.2), Vector3(0, 176, 0))
	_tray(b, "accent_mustard", 1)
	b.origin = Transform3D.IDENTITY
	b.box("paper", Vector3(0.21, 0.004, 0.3), Vector3(0.6, 0.004, 0.1), 0.0, Vector3(0, 25, 0))
	b.box("paper", Vector3(0.21, 0.004, 0.3), Vector3(0.63, 0.008, 0.07), 0.0, Vector3(0, 40, 0))
	return b.build()


static func lunch_b() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.origin = FurnitureBuilder.pose(Vector3(0.0, 0, 0.21), Vector3(0, -5, 0))
	_tray(b, "accent_blue", 1)
	b.origin = Transform3D.IDENTITY
	# Salt, pepper and a little plant that does not take part.
	b.cylinder("ceramic", 0.02, 0.07, Vector3(-0.5, 0, 0), 0.004, 10)
	b.cylinder("plastic_dark", 0.02, 0.07, Vector3(-0.55, 0, 0.03), 0.004, 10)
	b.cylinder("concrete", 0.05, 0.08, Vector3(-0.62, 0, -0.1), 0.005, 12)
	for i in 5:
		var out := Vector3(cos(i * 1.3), 0, sin(i * 1.3))
		b.leaf("leaf_pale", PackedVector3Array([Vector3(-0.62, 0.08, -0.1), Vector3(-0.62, 0.15, -0.1) + out * 0.04, Vector3(-0.62, 0.1, -0.1) + out * 0.11]), 0.04)
	return b.build()


static func kitchen_counter() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(3.2, 0.75), Vector2(0, 0.05))
	b.box("plastic_dark", Vector3(3.1, 0.1, 0.54), Vector3(0, 0.05, -0.02), 0.004)
	b.box("frosting", Vector3(3.18, 0.77, 0.6), Vector3(0, 0.485, 0), 0.008)
	b.box("wood_edge", Vector3(3.24, 0.04, 0.66), Vector3(0, 0.89, 0.01), 0.008)
	b.box("wood", Vector3(3.22, 0.008, 0.64), Vector3(0, 0.912, 0.01), 0.002)
	for i in 5:
		var x := -1.27 + i * 0.635
		if i == 2:
			# A little door hangs crooked here.
			b.box("accent_teal", Vector3(0.6, 0.7, 0.022), Vector3(x + 0.01, 0.475, 0.312), 0.006, Vector3(0, 0, -2.5))
		else:
			b.box("accent_teal", Vector3(0.61, 0.7, 0.022), Vector3(x, 0.485, 0.31), 0.006)
		b.box("chrome", Vector3(0.16, 0.014, 0.02), Vector3(x, 0.79, 0.33), 0.004)
	# Sink, tap and someone else's dishes.
	b.box("steel", Vector3(0.62, 0.012, 0.44), Vector3(0.45, 0.916, 0.01), 0.004)
	b.box("server_dark", Vector3(0.5, 0.004, 0.33), Vector3(0.45, 0.924, 0.03), 0.0)
	b.tube("chrome", FurnitureBuilder.smooth([Vector3(0.45, 0.92, -0.18), Vector3(0.45, 1.16, -0.18), Vector3(0.45, 1.22, -0.1), Vector3(0.45, 1.14, -0.03)], 4), 0.014, 8)
	b.box("chrome", Vector3(0.05, 0.014, 0.02), Vector3(0.5, 1.0, -0.16), 0.003)
	for i in 4:
		b.cylinder("ceramic", 0.1, 0.014, Vector3(0.38 + 0.02 * (i % 2), 0.925 + i * 0.016, 0.05), 0.005, 18, Vector3(3.0 * (i % 2), 0, 2.0 * i))
	_mug(b, Vector3(0.6, 0.925, 0.1), "accent_mustard")
	_mug(b, Vector3(0.9, 0.916, 0.12))
	_mug(b, Vector3(1.02, 0.916, 0.02), "accent_blue")
	b.box("accent_mustard", Vector3(0.1, 0.03, 0.06), Vector3(0.12, 0.932, 0.16), 0.008, Vector3(0, 12, 0))
	b.cylinder("leaf_pale", 0.03, 0.17, Vector3(0.12, 0.916, -0.12), 0.012, 10)
	b.cylinder("paper", 0.055, 0.24, Vector3(1.4, 0.916, -0.05), 0.004, 16)
	return b.build()


static func kitchen_wall_units() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 3:
		var x := -0.62 + i * 0.62
		b.box("frosting", Vector3(0.61, 0.62, 0.32), Vector3(x, 0, 0), 0.008)
		b.box("accent_teal", Vector3(0.59, 0.6, 0.02), Vector3(x, 0, 0.17), 0.006)
		b.box("chrome", Vector3(0.014, 0.14, 0.02), Vector3(x + 0.23, -0.2, 0.19), 0.004)
	_old_print(b, Vector2(0.4, 0.25), Vector3(0, 0.08, 0.182), Rect2(0, 256, 256, 160), Vector3(0, 0, 2))
	return b.build()


## Origin is the bottom.
static func kitchen_microwave() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_beige", Vector3(0.52, 0.3, 0.38), Vector3(0, 0.155, 0), 0.014)
	b.box("server_dark", Vector3(0.34, 0.22, 0.012), Vector3(-0.065, 0.16, 0.19), 0.006)
	b.box("glow_warm", Vector3(0.24, 0.13, 0.004), Vector3(-0.065, 0.16, 0.197), 0.0)
	b.box("cake_brown", Vector3(0.1, 0.05, 0.004), Vector3(-0.07, 0.12, 0.2), 0.0)
	b.box("chrome", Vector3(0.014, 0.2, 0.02), Vector3(0.125, 0.16, 0.205), 0.004)
	b.box("glow_teal", Vector3(0.08, 0.03, 0.004), Vector3(0.195, 0.24, 0.191), 0.0)
	for i in 6:
		b.box("plastic_dark", Vector3(0.022, 0.018, 0.006), Vector3(0.17 + (i % 2) * 0.04, 0.18 - (i / 2) * 0.035, 0.191), 0.002)
	return b.build()


static func fridge() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.75, 0.75), Vector2(0, 0.04))
	b.box("plastic_dark", Vector3(0.64, 0.07, 0.56), Vector3(0, 0.035, 0), 0.004)
	b.box("frosting", Vector3(0.68, 1.75, 0.62), Vector3(0, 0.94, 0), 0.03)
	b.box("frosting", Vector3(0.67, 1.12, 0.05), Vector3(0, 0.63, 0.335), 0.016)
	b.box("frosting", Vector3(0.67, 0.58, 0.05), Vector3(0, 1.5, 0.335), 0.016)
	b.box("chrome", Vector3(0.02, 0.4, 0.03), Vector3(-0.28, 0.95, 0.375), 0.006)
	b.box("chrome", Vector3(0.02, 0.24, 0.03), Vector3(-0.28, 1.42, 0.375), 0.006)
	_old_print(b, Vector2(0.18, 0.2), Vector3(0.12, 1.5, 0.3615), Rect2(256, 272, 128, 144), Vector3(0, 0, -5))
	_print(b, Vector2(0.3, 0.225), Vector3(0.1, 0.95, 0.3615), ROSTER, Vector3(0, 0, 3))
	for spot: Vector3 in [Vector3(0.12, 1.6, 0.362), Vector3(0.1, 1.06, 0.362)]:
		b.cylinder("accent_mustard", 0.015, 0.008, spot, 0.003, 10, Vector3(90, 0, 0))
	b.box("cardboard", Vector3(0.4, 0.2, 0.34), Vector3(0.05, 1.915, 0), 0.006, Vector3(0, 9, 0))
	return b.build()


static func vending_machine() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.05, 0.9), Vector2(0, 0.05))
	b.box("plastic_dark", Vector3(0.96, 0.08, 0.72), Vector3(0, 0.04, 0), 0.006)
	b.box("accent_blue", Vector3(1.0, 1.82, 0.78), Vector3(0, 0.99, 0), 0.03)
	b.box("server_dark", Vector3(0.72, 1.3, 0.03), Vector3(-0.1, 1.13, 0.385), 0.01)
	_print(b, Vector2(0.66, 1.2), Vector3(-0.1, 1.13, 0.402), VENDING, Vector3.ZERO, "floor_screens")
	b.box("server_dark", Vector3(0.72, 0.2, 0.03), Vector3(-0.1, 0.28, 0.385), 0.01)
	b.box("steel", Vector3(0.6, 0.12, 0.012), Vector3(-0.1, 0.28, 0.402), 0.006)
	b.box("server_dark", Vector3(0.15, 0.7, 0.02), Vector3(0.38, 1.2, 0.39), 0.006)
	b.box("glow_teal", Vector3(0.1, 0.06, 0.006), Vector3(0.38, 1.48, 0.402), 0.0)
	for i in 9:
		b.box("plastic_key", Vector3(0.026, 0.026, 0.01), Vector3(0.345 + (i % 3) * 0.035, 1.38 - (i / 3) * 0.035, 0.402), 0.003)
	b.box("chrome", Vector3(0.01, 0.06, 0.008), Vector3(0.38, 1.2, 0.402), 0.002)
	b.box("steel", Vector3(0.09, 0.06, 0.02), Vector3(0.38, 0.95, 0.4), 0.006)
	return b.build()


static func waste_station() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.3, 0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3:
		var x := -0.42 + i * 0.42
		var color: String = ["accent_teal", "accent_blue", "metal_light"][i]
		b.box("plastic_dark", Vector3(0.36, 0.72, 0.38), Vector3(x, 0.37, 0), 0.02)
		b.box(color, Vector3(0.4, 0.1, 0.42), Vector3(x, 0.78, 0), 0.02)
		b.box("server_dark", Vector3(0.22, 0.012, 0.16), Vector3(x, 0.827, 0), 0.0)
		b.box("paper", Vector3(0.2, 0.12, 0.006), Vector3(x, 0.52, 0.192), 0.0)
	b.crumple("paper", Vector3(0.0, 0.85, 0.02), 0.07, rng)
	b.cylinder("paper", 0.03, 0.1, Vector3(0.44, 0.8, 0.0), 0.004, 10, Vector3(20, 0, 15), 0.04)
	return b.build()


# --- Coffee machine. Separate parts: reservoir, water pipe, drip tray and cup. ---

static func coffee_cabinet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.5, 0.75), Vector2(0, 0.03))
	b.box("plastic_dark", Vector3(1.4, 0.08, 0.56), Vector3(0, 0.04, 0), 0.004)
	b.box("metal_green", Vector3(1.44, 0.74, 0.62), Vector3(0, 0.45, 0), 0.01)
	b.box("wood", Vector3(1.5, 0.04, 0.68), Vector3(0, 0.84, 0.01), 0.008)
	for x: float in [-0.36, 0.36]:
		b.box("metal_green_light", Vector3(0.68, 0.66, 0.022), Vector3(x, 0.45, 0.318), 0.006)
		b.box("chrome", Vector3(0.014, 0.16, 0.02), Vector3(x * 0.2, 0.62, 0.336), 0.004)
	# Cups, sugar and a ring from last week.
	for i in 3:
		b.cylinder("paper", 0.036, 0.2 - i * 0.04, Vector3(0.52, 0.86, -0.14 + i * 0.11), 0.004, 12, Vector3.ZERO, 0.042)
	b.box("cardboard", Vector3(0.12, 0.08, 0.16), Vector3(0.62, 0.9, 0.18), 0.004, Vector3(0, 10, 0))
	b.cylinder("coffee", 0.06, 0.003, Vector3(0.4, 0.859, 0.2), 0.001, 16)
	return b.build()


## Stands on the cabinet; origin is the top.
static func coffee_body() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.78, 0.05, 0.54), Vector3(0, 0.025, 0), 0.01)
	b.box("server_dark", Vector3(0.74, 0.8, 0.32), Vector3(0, 0.45, -0.1), 0.02)
	b.box("steel", Vector3(0.78, 0.36, 0.52), Vector3(0, 0.72, 0), 0.03)
	for x: float in [-0.35, 0.35]:
		b.box("steel", Vector3(0.08, 0.64, 0.5), Vector3(x, 0.36, 0), 0.018)
	_print(b, Vector2(0.4, 0.3), Vector3(-0.12, 0.73, 0.2615), DRINKS, Vector3.ZERO, "floor_screens")
	for i in 3:
		b.cylinder("accent_mustard" if i == 2 else "chrome", 0.028, 0.016, Vector3(0.22, 0.83 - i * 0.09, 0.258), 0.005, 14, Vector3(90, 0, 0))
	b.box("led_amber", Vector3(0.02, 0.02, 0.006), Vector3(0.32, 0.83, 0.261), 0.002)
	# Spouts and steam pipe.
	b.box("chrome", Vector3(0.16, 0.06, 0.1), Vector3(-0.08, 0.51, 0.14), 0.014)
	for x: float in [-0.12, -0.04]:
		b.cylinder("chrome", 0.013, 0.05, Vector3(x, 0.44, 0.15), 0.003, 8)
	b.tube("chrome", FurnitureBuilder.smooth([Vector3(0.2, 0.55, 0.12), Vector3(0.21, 0.42, 0.17), Vector3(0.23, 0.24, 0.17)], 3), 0.01, 6)
	return b.build()


static func coffee_hopper() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.lathe("coffee", [Vector2(0.06, 0.0), Vector2(0.15, 0.1), Vector2(0.155, 0.16), Vector2(0.0, 0.19)], Vector3.ZERO, 18)
	b.lathe("glass_clear", [Vector2(0.07, 0.0), Vector2(0.17, 0.11), Vector2(0.175, 0.3)], Vector3.ZERO, 18)
	b.cylinder("plastic_dark", 0.185, 0.03, Vector3(0, 0.3, 0), 0.01, 18)
	b.cylinder("chrome", 0.025, 0.03, Vector3(0, 0.33, 0), 0.008, 10)
	return b.build()


static func coffee_tray() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("steel", Vector3(0.56, 0.03, 0.26), Vector3(0, 0.015, 0), 0.008)
	for i in 9:
		b.box("server_dark", Vector3(0.03, 0.004, 0.2), Vector3(-0.22 + i * 0.055, 0.031, 0), 0.0)
	return b.build()


static func coffee_cup() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_mug(b, Vector3.ZERO, "ceramic")
	return b.build()


## Water pipe along the wall to the machine, with an emergency repair.
static func coffee_pipe() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.tube("brass", FurnitureBuilder.smooth([Vector3(0.36, 0.55, -0.22), Vector3(0.48, 0.55, -0.24), Vector3(0.52, 0.66, -0.26), Vector3(0.52, 1.3, -0.26)], 4), 0.018, 8)
	b.cylinder("accent_mustard", 0.032, 0.09, Vector3(0.52, 0.86, -0.26), 0.008, 10)
	b.cylinder("brass", 0.034, 0.03, Vector3(0.52, 1.08, -0.26), 0.006, 10)
	b.box("accent_blue", Vector3(0.1, 0.018, 0.024), Vector3(0.52, 1.1, -0.215), 0.006)
	return b.build()


# --- Treat ---

static func treat_table() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.1, 0.95))
	b.box("tablecloth", Vector3(2.0, 0.02, 0.86), Vector3(0, 0.75, 0), 0.008)
	b.box("tablecloth", Vector3(2.0, 0.52, 0.86), Vector3(0, 0.49, 0), 0.02, Vector3.ZERO, Vector2(1.0, 1.0))
	# Stripes on the tablecloth, in the house style.
	for i in 7:
		var x := -0.84 + i * 0.28
		b.box("accent_teal" if i % 2 else "accent_mustard", Vector3(0.1, 0.54, 0.006), Vector3(x, 0.49, 0.432), 0.0)
		b.box("accent_teal" if i % 2 else "accent_mustard", Vector3(0.1, 0.004, 0.86), Vector3(x, 0.7615, 0), 0.0)
	for i in 3:
		b.box("accent_teal" if i % 2 else "accent_mustard", Vector3(0.006, 0.54, 0.1), Vector3(1.002, 0.49, -0.28 + i * 0.28), 0.0)
	for x: float in [-0.92, 0.92]:
		for z: float in [-0.36, 0.36]:
			b.box("steel", Vector3(0.04, 0.26, 0.04), Vector3(x, 0.13, z), 0.006)
	return b.build()


## Little plates, forks, lemonade and napkins. Origin is the table top.
static func treat_plates() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 5:
		b.cylinder("paper", 0.095, 0.006, Vector3(0.62 + 0.004 * (i % 2), i * 0.008, 0.12), 0.002, 18)
	for i in 3:
		b.cylinder("accent_teal", 0.032, 0.1, Vector3(-0.62 + i * 0.1, 0, 0.18 - (i % 2) * 0.08), 0.004, 12, Vector3.ZERO, 0.042)
		b.cylinder("accent_mustard", 0.036, 0.003, Vector3(-0.62 + i * 0.1, 0.092, 0.18 - (i % 2) * 0.08), 0.001, 12)
	b.cylinder("accent_mustard", 0.05, 0.2, Vector3(-0.76, 0, -0.12), 0.01, 14)
	b.cylinder("plastic_dark", 0.02, 0.05, Vector3(-0.76, 0.2, -0.12), 0.004, 10)
	b.box("accent_blue", Vector3(0.16, 0.04, 0.16), Vector3(0.68, 0.02, -0.18), 0.004, Vector3(0, 15, 0))
	# One piece is already gone. Nobody knows who took it.
	b.cylinder("paper", 0.095, 0.006, Vector3(0.4, 0, 0.24), 0.002, 18)
	b.box("cake_brown", Vector3(0.11, 0.05, 0.06), Vector3(0.4, 0.032, 0.24), 0.006, Vector3(0, 35, 0))
	b.box("frosting", Vector3(0.11, 0.014, 0.06), Vector3(0.4, 0.063, 0.24), 0.005, Vector3(0, 35, 0))
	return b.build()


static func cake_stand() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.lathe("ceramic", [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.12, 0.014), Vector2(0.03, 0.04), Vector2(0.03, 0.1),
			Vector2(0.1, 0.12), Vector2(0.3, 0.125), Vector2(0.3, 0.14), Vector2(0, 0.14)], Vector3.ZERO, 28)
	return b.build()


## Two tiers. Origin is the cake stand.
static func cake() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("cake_brown", 0.25, 0.13, Vector3(0, 0, 0), 0.01, 28)
	b.cylinder("frosting", 0.258, 0.035, Vector3(0, 0.115, 0), 0.014, 28)
	b.cylinder("accent_mustard", 0.255, 0.014, Vector3(0, 0.055, 0), 0.004, 28)
	b.cylinder("cake_brown", 0.165, 0.11, Vector3(0, 0.15, 0), 0.008, 24)
	b.cylinder("frosting", 0.172, 0.035, Vector3(0, 0.24, 0), 0.014, 24)
	for i in 12:
		var out := Vector3(cos(TAU * i / 12), 0, sin(TAU * i / 12))
		b.lathe("frosting", [Vector2(0.026, 0), Vector2(0.02, 0.02), Vector2(0, 0.034)], out * 0.215 + Vector3(0, 0.148, 0), 8)
	_print(b, Vector2(0.22, 0.157), Vector3(0.0, 0.2765, 0.0), CAKE_TEXT, Vector3(-90, 45, 0))
	return b.build()


static func cake_candles() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 6:
		var out := Vector3(cos(TAU * (i + 0.5) / 6), 0, sin(TAU * (i + 0.5) / 6)) * 0.14
		b.cylinder(["accent_teal", "accent_blue", "paper"][i % 3], 0.009, 0.09, out, 0.002, 8)
		b.lathe("glow_warm", [Vector2(0.0, 0.0), Vector2(0.011, 0.014), Vector2(0.0, 0.045)], out + Vector3(0, 0.092, 0), 8)
	return b.build()


static func cake_knife() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("chrome", Vector3(0.24, 0.006, 0.035), Vector3(0.06, 0.01, 0), 0.002)
	b.box("wood_edge", Vector3(0.13, 0.02, 0.028), Vector3(-0.12, 0.012, 0), 0.006)
	return b.build()


## Garland of 3 m with little flags. Origin is the middle, at the height of the hooks.
static func garland() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rope := PackedVector3Array()
	for i in 17:
		var t := i / 16.0 * 2.0 - 1.0
		rope.append(Vector3(t * 1.5, -0.32 * (1.0 - t * t), 0))
	b.tube("paper", rope, 0.006, 5)
	var colors := ["accent_mustard", "accent_teal", "paper", "accent_blue"]
	for i in 14:
		var t := (i + 0.5) / 14.0 * 2.0 - 1.0
		var top := Vector3(t * 1.5, -0.32 * (1.0 - t * t) - 0.125, 0.004)
		b.box(colors[i % 4], Vector3(0.012, 0.24, 0.006), top, 0.0, Vector3(3.0 * (i % 3), 0, -13.0 * t), Vector2(15.0, 1.0))
	return b.build()


static func menu_board() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("wood_edge", Vector3(1.0, 1.0, 0.04), Vector3.ZERO, 0.01)
	_print(b, Vector2(0.9, 0.9), Vector3(0, 0, 0.022), MENU)
	return b.build()


# --- Copier. Lid and feeder rotate around the back edge; the origin of the lid
# --- is the hinge, that of the feeder too. ---

static func copier_body() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.9, 1.15))
	b.box("plastic_dark", Vector3(1.5, 0.1, 0.86), Vector3(0, 0.05, 0), 0.01)
	b.box("plastic_beige", Vector3(1.6, 0.86, 0.94), Vector3(0, 0.52, 0), 0.035)
	b.box("metal_green", Vector3(1.61, 0.12, 0.95), Vector3(0, 0.86, 0), 0.02)
	b.box("frosting", Vector3(1.62, 0.1, 0.96), Vector3(0, 0.97, 0), 0.025)
	# Bottom drawers and a door full of warnings.
	for i in 2:
		b.box("frosting", Vector3(0.72, 0.17, 0.03), Vector3(-0.36, 0.22 + i * 0.2, 0.475), 0.01)
		b.box("plastic_dark", Vector3(0.26, 0.026, 0.02), Vector3(-0.36, 0.27 + i * 0.2, 0.493), 0.006)
	b.box("frosting", Vector3(0.7, 0.6, 0.03), Vector3(0.4, 0.44, 0.475), 0.012)
	b.box("accent_mustard", Vector3(0.24, 0.16, 0.004), Vector3(0.28, 0.58, 0.493), 0.0)
	b.box("paper", Vector3(0.2, 0.26, 0.004), Vector3(0.56, 0.42, 0.493), 0.0, Vector3(0, 0, -4))
	b.box("plastic_dark", Vector3(0.03, 0.2, 0.02), Vector3(0.12, 0.42, 0.495), 0.006)
	# Control panel on an arm.
	b.box("plastic_dark", Vector3(0.52, 0.03, 0.2), Vector3(0.45, 1.04, 0.52), 0.01, Vector3(28, 0, 0))
	_print(b, Vector2(0.32, 0.16), Vector3(0.38, 1.0615, 0.53), COPIER_PANEL, Vector3(-62, 0, 0), "floor_screens")
	for i in 6:
		b.box("plastic_key", Vector3(0.028, 0.014, 0.028), Vector3(0.6 + (i % 2) * 0.04, 1.075 - (i / 2) * 0.021, 0.48 + (i / 2) * 0.04), 0.004, Vector3(28, 0, 0))
	# Output tray on the right with a sizeable stack.
	b.box("plastic_dark", Vector3(0.5, 0.025, 0.6), Vector3(1.02, 0.74, 0.0), 0.008, Vector3(0, 0, 10))
	b.box("paper", Vector3(0.3, 0.11, 0.42), Vector3(1.0, 0.8, 0.0), 0.003, Vector3(0, 4, 10))
	b.box("paper", Vector3(0.3, 0.004, 0.42), Vector3(1.03, 0.87, 0.02), 0.0, Vector3(0, -9, 12))
	return b.build()


## The glass plate with the light under it.
static func copier_glass() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("server_dark", Vector3(0.96, 0.012, 0.6), Vector3.ZERO, 0.004)
	b.box("glow_white", Vector3(0.88, 0.004, 0.52), Vector3(0, 0.007, 0), 0.0)
	return b.build()


## Lid. Origin is the hinge at the back, the lid sticks out towards +Z.
static func copier_lid() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("frosting", Vector3(1.04, 0.07, 0.68), Vector3(0, 0.035, 0.34), 0.02)
	b.box("paper", Vector3(0.94, 0.006, 0.58), Vector3(0, -0.003, 0.34), 0.0)
	b.box("plastic_dark", Vector3(0.3, 0.02, 0.03), Vector3(0, 0.02, 0.69), 0.006)
	for x: float in [-0.36, 0.36]:
		b.cylinder("plastic_dark", 0.03, 0.12, Vector3(x - 0.06, 0.0, 0), 0.004, 12, Vector3(0, 0, -90))
	return b.build()


## Automatic feeder, on top of the lid. Same origin as the lid.
static func copier_feeder() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_beige", Vector3(0.4, 0.18, 0.56), Vector3(-0.3, 0.16, 0.34), 0.03)
	b.box("server_dark", Vector3(0.012, 0.05, 0.44), Vector3(-0.098, 0.17, 0.34), 0.002)
	b.box("plastic_dark", Vector3(0.52, 0.02, 0.46), Vector3(0.16, 0.2, 0.34), 0.006, Vector3(0, 0, 16))
	b.box("paper", Vector3(0.42, 0.04, 0.3), Vector3(0.14, 0.225, 0.34), 0.002, Vector3(0, 0, 16))
	b.box("led_green", Vector3(0.03, 0.01, 0.03), Vector3(-0.42, 0.252, 0.54), 0.002)
	return b.build()


## Sorting tower to the left of the machine.
static func copier_sorter() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_beige", Vector3(0.44, 1.5, 0.8), Vector3(0, 0.77, 0), 0.03)
	b.box("server_dark", Vector3(0.36, 1.12, 0.02), Vector3(0, 0.86, 0.395), 0.004)
	for i in 8:
		var y := 0.36 + i * 0.13
		b.box("plastic_dark", Vector3(0.38, 0.012, 0.22), Vector3(0, y, 0.48), 0.004, Vector3(-12, 0, 0))
		b.box("paper", Vector3(0.3, 0.012 + 0.008 * (i * 5 % 4), 0.2), Vector3(0.01 * (i % 3), y + 0.018, 0.48), 0.001, Vector3(-12, 3.0 * (i % 3) - 3.0, 0))
	b.box("led_amber", Vector3(0.05, 0.03, 0.05), Vector3(0.12, 1.535, 0.25), 0.008)
	return b.build()


## Paper tray, half open.
static func copier_drawer() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.66, 0.12, 0.36), Vector3(0, 0, -0.18), 0.004)
	b.box("frosting", Vector3(0.72, 0.17, 0.03), Vector3(0, 0, 0.012), 0.01)
	b.box("plastic_dark", Vector3(0.26, 0.026, 0.02), Vector3(0, 0.05, 0.03), 0.006)
	b.box("paper", Vector3(0.5, 0.06, 0.3), Vector3(0, 0.05, -0.17), 0.002)
	return b.build()


static func copier_cable() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(1.25, 0.32, -0.62), Vector3(1.22, 0.05, -0.55), Vector3(1.4, 0.016, -0.2),
			Vector3(1.32, 0.016, 0.3), Vector3(1.05, 0.016, 0.32), Vector3(0.7, 0.03, 0.2)], 5), 0.013, 6)
	b.box("plastic_key", Vector3(0.06, 0.09, 0.05), Vector3(1.25, 0.34, -0.64), 0.008)
	return b.build()


static func _ream(b: FurnitureBuilder, base: Vector3, turn := 0.0, open := false) -> void:
	b.box("paper" if open else ["accent_blue", "accent_teal", "paper_manila"][absi(int(base.x * 40.0 + base.y * 90.0)) % 3],
			Vector3(0.214, 0.052, 0.3), base + Vector3(0, 0.027, 0), 0.003, Vector3(0, turn, 0))
	if not open:
		b.box("paper", Vector3(0.216, 0.03, 0.1), base + Vector3(0, 0.027, 0), 0.0, Vector3(0, turn, 0))


static func paper_shelf() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.7, 0.6))
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.19, 0.19]:
			b.box("metal_light", Vector3(0.035, 1.9, 0.035), Vector3(x, 0.95, z), 0.004)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for level in 4:
		var y := 0.12 + level * 0.56
		b.box("metal_green", Vector3(1.6, 0.03, 0.44), Vector3(0, y, 0), 0.006)
		if level == 3:
			continue
		for column in 6:
			var x := -0.62 + column * 0.248
			for i in rng.randi_range(1, 6):
				_ream(b, Vector3(x, y + 0.016 + i * 0.053 - 0.053, 0.03), rng.randf_range(-4, 4), rng.randf() < 0.35)
	b.box("cardboard", Vector3(0.44, 0.28, 0.36), Vector3(-0.45, 1.96, 0), 0.006, Vector3(0, 6, 0))
	b.box("cardboard", Vector3(0.4, 0.24, 0.36), Vector3(0.2, 1.94, 0), 0.006, Vector3(0, -4, 0))
	b.box("paper", Vector3(0.14, 0.1, 0.004), Vector3(0.21, 1.94, 0.184), 0.0, Vector3(0, -4, 0))
	return b.build()


static func paper_pallet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.15, 0.9))
	for i in 5:
		b.box("wood", Vector3(0.16, 0.022, 0.8), Vector3(-0.42 + i * 0.21, 0.13, 0), 0.003)
	for z: float in [-0.34, 0.0, 0.34]:
		b.box("wood_edge", Vector3(1.0, 0.1, 0.09), Vector3(0, 0.06, z), 0.004)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for layer in 4:
		for column in 3:
			for row in 2:
				if layer == 3 and column + row > 1:
					continue
				var center := Vector3(-0.31 + column * 0.31, 0.25 + layer * 0.215, -0.2 + row * 0.39)
				b.box("cardboard", Vector3(0.3, 0.21, 0.37), center, 0.004, Vector3(0, rng.randf_range(-3, 3), 0))
				b.box("paper", Vector3(0.13, 0.08, 0.003), center + Vector3(0, 0, 0.187), 0.0)
				b.box("paper_manila", Vector3(0.06, 0.003, 0.37), center + Vector3(0, 0.1055, 0), 0.0)
	return b.build()


## Wobbly stacks of prints on the floor.
static func paper_stacks() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.95, 0.75))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for stack: Array in [[Vector3(-0.25, 0, -0.1), 22], [Vector3(0.05, 0, 0.12), 13], [Vector3(0.32, 0, -0.12), 30]]:
		var place: Vector3 = stack[0]
		for i: int in stack[1]:
			place += Vector3(rng.randf_range(-0.008, 0.009), 0, rng.randf_range(-0.008, 0.008))
			var color: String = "paper" if i % 6 else ["paper_manila", "accent_teal", "accent_mustard"][i / 6 % 3]
			b.box(color, Vector3(0.215, 0.03, 0.3), place + Vector3(0, 0.015 + i * 0.03, 0), 0.002, Vector3(0, rng.randf_range(-9, 9), 0))
	return b.build()


## Sheets that will never be picked up.
static func paper_loose() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 11:
		var angle := rng.randf_range(0, TAU)
		var center := Vector3(cos(angle), 0, sin(angle) * 0.7) * rng.randf_range(0.15, 0.85)
		center.y = 0.014 + i * 0.0015
		var turn := rng.randf_range(0, 180)
		if i % 3 == 0:
			_old_print(b, Vector2(0.21, 0.28), center, Rect2(0, 0, 192, 256), Vector3(-90, turn, 0))
		else:
			b.picture("paper", Vector2(0.21, 0.297), center, Vector3(-90, turn, 0))
	return b.build()


# --- MeetingRoom ---

## Long in the z direction, 4.2 x 1.3 m.
static func meeting_table() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.4, 4.3))
	b.box("wood_edge", Vector3(1.3, 0.045, 4.2), Vector3(0, 0.715, 0), 0.018)
	b.box("wood", Vector3(1.25, 0.012, 4.15), Vector3(0, 0.738, 0), 0.005)
	b.box("plastic_dark", Vector3(0.2, 0.006, 3.2), Vector3(0, 0.745, 0), 0.002)
	for z: float in [-1.4, 1.4]:
		b.box("metal_green", Vector3(0.5, 0.62, 0.5), Vector3(0, 0.38, z), 0.03, Vector3.ZERO, Vector2(1.2, 1.2))
		b.box("plastic_dark", Vector3(0.7, 0.07, 0.7), Vector3(0, 0.035, z), 0.014)
	b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(0, 0.6, 0.2), Vector3(0.03, 0.2, 0.3), Vector3(0.2, 0.014, 0.45), Vector3(0.9, 0.014, 0.1)], 5), 0.01, 5)
	return b.build()


static func meeting_clutter() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	# Conference phone: nobody knows whether someone is listening in.
	for i in 3:
		b.origin = FurnitureBuilder.pose(Vector3.ZERO, Vector3(0, 120.0 * i, 0))
		b.box("plastic_dark", Vector3(0.09, 0.035, 0.2), Vector3(0, 0.024, 0.09), 0.014, Vector3(6, 0, 0))
	b.origin = Transform3D.IDENTITY
	b.cylinder("plastic_dark", 0.075, 0.05, Vector3.ZERO, 0.016, 18)
	b.cylinder("glow_teal", 0.02, 0.006, Vector3(0, 0.049, 0), 0.002, 12)
	for place: Array in [[Vector3(-0.42, 0, -1.0), 90.0, 0], [Vector3(-0.42, 0, 0.7), 84.0, 1], [Vector3(0.42, 0, -1.0), -95.0, 1], [Vector3(0.42, 0, 0.7), -90.0, 0]]:
		b.origin = FurnitureBuilder.pose(place[0], Vector3(0, place[1], 0))
		b.box("paper", Vector3(0.2, 0.004, 0.28), Vector3(0, 0.005, 0), 0.0)
		_old_print(b, Vector2(0.2, 0.28), Vector3(0, 0.0085, 0), Rect2(0, 0, 192, 256) if place[2] == 0 else Rect2(384, 256, 128, 256), Vector3(-90, 180, 0))
		b.cylinder("accent_mustard", 0.005, 0.15, Vector3(0.14, 0.01, 0.07), 0.001, 6, Vector3(-90, 8, 0))
		if place[2] == 0:
			_mug(b, Vector3(-0.2, 0.002, -0.08), "accent_blue")
	b.origin = Transform3D.IDENTITY
	b.lathe("water", [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.065, 0.13), Vector2(0.03, 0.2), Vector2(0.036, 0.23)], Vector3(0.06, 0.002, -0.55), 14)
	for x: float in [-0.12, 0.17]:
		b.cylinder("water", 0.03, 0.09, Vector3(x, 0.002, -0.48), 0.003, 12, Vector3.ZERO, 0.036)
	return b.build()


## Screen on the wall. Origin is the middle.
static func presentation_screen() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("server_dark", Vector3(2.72, 1.78, 0.06), Vector3(0, 0, -0.03), 0.016)
	_print(b, Vector2(2.6, 1.67), Vector3(0, 0.0, 0.002), CHART, Vector3.ZERO, "floor_screens")
	b.box("plastic_dark", Vector3(0.12, 0.05, 0.06), Vector3(0, 0.92, 0.0), 0.012)
	b.cylinder("glow_teal", 0.012, 0.01, Vector3(0, 0.92, 0.028), 0.002, 10, Vector3(90, 0, 0))
	return b.build()


static func flip_over() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.9, 0.7))
	b.tube("metal_light", PackedVector3Array([Vector3(-0.42, 0, 0.24), Vector3(-0.3, 1.86, -0.02)]), 0.016, 6)
	b.tube("metal_light", PackedVector3Array([Vector3(0.42, 0, 0.24), Vector3(0.3, 1.86, -0.02)]), 0.016, 6)
	b.tube("metal_light", PackedVector3Array([Vector3(0, 0, -0.42), Vector3(0, 1.8, -0.05)]), 0.016, 6)
	b.origin = FurnitureBuilder.pose(Vector3(0, 1.3, 0.07), Vector3(-8, 0, 0))
	b.box("metal_green", Vector3(0.78, 1.08, 0.02), Vector3.ZERO, 0.006)
	b.box("paper", Vector3(0.7, 1.0, 0.02), Vector3(0, 0.0, 0.018), 0.002)
	_print(b, Vector2(0.7, 1.0), Vector3(0, 0, 0.0295), FLIP)
	b.box("plastic_dark", Vector3(0.74, 0.04, 0.05), Vector3(0, 0.51, 0.02), 0.01)
	b.box("metal_light", Vector3(0.6, 0.012, 0.07), Vector3(0, -0.53, 0.04), 0.004)
	for i in 3:
		b.cylinder(["accent_blue", "plastic_dark", "accent_teal"][i], 0.011, 0.12, Vector3(-0.12 - i * 0.1, -0.513, 0.04), 0.003, 8, Vector3(0, i * 6.0, 90))
	return b.build()


static func sideboard() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.7, 0.6))
	b.box("wood_edge", Vector3(1.6, 0.62, 0.42), Vector3(0, 0.41, 0), 0.01)
	for i in 3:
		b.box("wood", Vector3(0.51, 0.54, 0.02), Vector3(-0.525 + i * 0.525, 0.41, 0.215), 0.006)
		b.box("chrome", Vector3(0.1, 0.012, 0.018), Vector3(-0.525 + i * 0.525, 0.61, 0.232), 0.003)
	for x: float in [-0.7, 0.7]:
		b.box("plastic_dark", Vector3(0.05, 0.1, 0.34), Vector3(x, 0.05, 0), 0.006)
	# Awards for best employee, never handed out.
	for i in 3:
		var base := Vector3(-0.55 + i * 0.24, 0.72, -0.02 + 0.05 * (i % 2))
		b.box("wood_edge", Vector3(0.1, 0.05, 0.1), base + Vector3(0, 0.025, 0), 0.006)
		b.lathe("brass", [Vector2(0.03, 0.05), Vector2(0.012, 0.08), Vector2(0.015, 0.11), Vector2(0.05, 0.15), Vector2(0.056, 0.21), Vector2(0.046, 0.21), Vector2(0.0, 0.15)], base, 14)
	b.box("cardboard", Vector3(0.36, 0.2, 0.28), Vector3(0.45, 0.82, 0), 0.006, Vector3(0, 12, 0))
	return b.build()


# --- Toilets ---

static func toilet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.55, 0.8))
	b.box("frosting", Vector3(0.4, 0.4, 0.18), Vector3(0, 0.72, -0.27), 0.03)
	b.box("frosting", Vector3(0.43, 0.04, 0.21), Vector3(0, 0.935, -0.27), 0.014)
	b.cylinder("chrome", 0.028, 0.012, Vector3(0, 0.954, -0.27), 0.004, 12)
	b.box("frosting", Vector3(0.24, 0.4, 0.34), Vector3(0, 0.2, -0.08), 0.05, Vector3.ZERO, Vector2(1.2, 1.15))
	var egg := func(points: Array[Vector2], material: String, y: float) -> void:
		b.origin = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.3)), Vector3(0, y, 0.05))
		b.lathe(material, points, Vector3.ZERO, 22)
		b.origin = Transform3D.IDENTITY
	egg.call([Vector2(0.11, 0.0), Vector2(0.17, 0.1), Vector2(0.19, 0.2), Vector2(0.15, 0.2), Vector2(0.1, 0.08), Vector2(0, 0.06)] as Array[Vector2], "frosting", 0.22)
	egg.call([Vector2(0.12, 0.004), Vector2(0.2, 0.0), Vector2(0.205, 0.02), Vector2(0.125, 0.022), Vector2(0.12, 0.004)] as Array[Vector2], "accent_teal", 0.425)
	egg.call([Vector2(0, 0.0), Vector2(0.13, 0.0)] as Array[Vector2], "water", 0.34)
	b.box("accent_teal", Vector3(0.38, 0.44, 0.022), Vector3(0, 0.68, -0.14), 0.01, Vector3(-10, 0, 0))
	b.cylinder("plastic_dark", 0.05, 0.1, Vector3(-0.38, 0, -0.24), 0.008, 12)
	b.cylinder("paper", 0.012, 0.3, Vector3(-0.38, 0.08, -0.24), 0.003, 8)
	return b.build()


## Partition along the z axis, 1.5 m deep. Low, because transparency is a core value.
static func stall_partition() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("accent_teal", Vector3(0.035, 0.82, 1.5), Vector3(0, 0.56, 0), 0.008)
	b.box("steel", Vector3(0.05, 0.035, 1.52), Vector3(0, 0.98, 0), 0.008)
	b.box("steel", Vector3(0.05, 1.0, 0.05), Vector3(0, 0.5, 0.74), 0.008)
	b.cylinder("steel", 0.035, 0.02, Vector3(0, 0, 0.74), 0.004, 10)
	b.cylinder("steel", 0.02, 0.16, Vector3(0, 0, -0.5), 0.004, 10)
	return b.build()


## Little door, origin is the hinge; sticks out towards +X.
static func stall_door() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("accent_teal", Vector3(0.8, 0.78, 0.03), Vector3(0.42, 0.56, 0), 0.008)
	b.cylinder("steel", 0.03, 0.02, Vector3(0.74, 0.7, 0.014), 0.006, 12, Vector3(90, 0, 0))
	b.box("led_green", Vector3(0.05, 0.018, 0.004), Vector3(0.74, 0.76, 0.016), 0.0)
	return b.build()


static func washbasins() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.2, 0.6))
	b.box("frosting", Vector3(2.1, 0.09, 0.54), Vector3(0, 0.82, 0), 0.016)
	b.box("metal_green", Vector3(2.0, 0.2, 0.46), Vector3(0, 0.68, -0.02), 0.01)
	for x: float in [-0.92, 0.92]:
		b.box("steel", Vector3(0.05, 0.6, 0.4), Vector3(x, 0.3, -0.03), 0.008)
	for i in 3:
		var x := -0.68 + i * 0.68
		b.origin = Transform3D(Basis.from_scale(Vector3(1.25, 1, 1)), Vector3(x, 0.8, 0.04))
		b.lathe("ceramic", [Vector2(0.18, 0.066), Vector2(0.18, 0.08), Vector2(0.165, 0.08), Vector2(0.15, 0.068)], Vector3.ZERO, 22)
		b.cylinder("mirror", 0.152, 0.004, Vector3(0, 0.066, 0), 0.001, 22)
		b.origin = Transform3D.IDENTITY
		b.cylinder("server_dark", 0.02, 0.003, Vector3(x, 0.8705, 0.04), 0.001, 10)
		b.tube("chrome", FurnitureBuilder.smooth([Vector3(x, 0.86, -0.2), Vector3(x, 1.02, -0.2), Vector3(x, 1.05, -0.13), Vector3(x, 1.0, -0.07)], 4), 0.014, 8)
		b.tube("steel", FurnitureBuilder.smooth([Vector3(x, 0.6, 0), Vector3(x, 0.42, 0), Vector3(x, 0.4, -0.12), Vector3(x, 0.44, -0.24)], 3), 0.02, 8)
		b.cylinder("accent_mustard", 0.026, 0.12, Vector3(x + 0.3, 0.866, -0.14), 0.006, 10)
		b.cylinder("plastic_dark", 0.01, 0.04, Vector3(x + 0.3, 0.986, -0.14), 0.002, 8)
	return b.build()


## Three mirrors without real reflection: a plane with some light streaks.
static func mirrors() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 3:
		var x := -0.68 + i * 0.68
		b.box("steel", Vector3(0.58, 0.92, 0.03), Vector3(x, 0, 0), 0.01)
		b.box("mirror", Vector3(0.53, 0.87, 0.012), Vector3(x, 0, 0.012), 0.002)
		for line: Array in [[-0.08, 0.09, 0.62], [0.06, 0.03, 0.44]]:
			b.box("steel", Vector3(line[1], line[2], 0.002), Vector3(x + line[0], 0.06, 0.0188), 0.0, Vector3(0, 0, -28))
	return b.build()


static func hand_dryer() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("steel", Vector3(0.3, 0.32, 0.2), Vector3.ZERO, 0.04)
	b.box("server_dark", Vector3(0.16, 0.012, 0.1), Vector3(0, -0.158, 0.02), 0.0)
	b.cylinder("chrome", 0.035, 0.014, Vector3(0, 0.02, 0.1), 0.005, 14, Vector3(90, 0, 0))
	b.box("led_amber", Vector3(0.02, 0.02, 0.006), Vector3(0.1, 0.11, 0.101), 0.002)
	return b.build()


## Cleaning cart. The bucket stands separately in front of it, see cleaning_bucket.
static func cleaning_cart() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.1, 0.65), Vector2(0.0, 0))
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.2, 0.2]:
			b.box("steel", Vector3(0.03, 0.88, 0.03), Vector3(x, 0.52, z), 0.005)
			b.cylinder("plastic_dark", 0.05, 0.03, Vector3(x, 0.05, z - 0.015), 0.008, 12, Vector3(90, 0, 0))
	for y: float in [0.16, 0.92]:
		b.box("accent_blue", Vector3(0.9, 0.05, 0.48), Vector3(0, y, 0), 0.012)
	b.tube("steel", FurnitureBuilder.smooth([Vector3(0.44, 0.9, -0.2), Vector3(0.56, 1.02, -0.2), Vector3(0.56, 1.02, 0.2), Vector3(0.44, 0.9, 0.2)], 4), 0.014, 6)
	# Rubbish bag on the side.
	b.box("plastic_dark", Vector3(0.36, 0.66, 0.42), Vector3(-0.2, 0.56, 0), 0.08, Vector3.ZERO, Vector2(1.05, 1.02))
	b.cushion("server_dark", Vector3(0.38, 0.12, 0.44), Vector3(-0.2, 0.96, 0), 0.05)
	for i in 4:
		var color: String = ["accent_mustard", "accent_teal", "leaf_pale", "bucket_blue"][i]
		b.cylinder(color, 0.04, 0.2, Vector3(0.1 + (i % 2) * 0.13, 0.945, -0.1 + (i / 2) * 0.17), 0.012, 12)
		b.cylinder("paper", 0.016, 0.06, Vector3(0.1 + (i % 2) * 0.13, 1.14, -0.1 + (i / 2) * 0.17), 0.004, 8)
	for i in 6:
		b.cylinder("paper", 0.055, 0.1, Vector3(0.1 + (i % 3) * 0.12, 0.19 + (i / 3) * 0.1, 0.08), 0.01, 14)
	b.box("accent_mustard", Vector3(0.24, 0.02, 0.16), Vector3(0.28, 0.955, 0.17), 0.006, Vector3(0, 10, 0))
	return b.build()


static func cleaning_mop() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.tube("wood", PackedVector3Array([Vector3(0, 0.12, 0), Vector3(-0.1, 1.45, -0.16)]), 0.014, 8)
	b.cylinder("bucket_blue", 0.05, 0.06, Vector3(0, 0.09, 0), 0.01, 12)
	for i in 14:
		var out := Vector3(cos(i * 1.7), 0, sin(i * 1.7))
		b.tube("tablecloth", FurnitureBuilder.smooth([Vector3(0, 0.11, 0) + out * 0.03, Vector3(0, 0.08, 0) + out * 0.09, Vector3(0, 0.014, 0) + out * (0.12 + 0.03 * (i % 3))], 3), 0.014, 5)
	return b.build()


## Separate bucket on wheels with wringer. The suds are a separate part.
static func cleaning_bucket() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.5, 0.5))
	for i in 4:
		b.cylinder("plastic_dark", 0.026, 0.05, Vector3(cos(PI / 4 + i * PI / 2), 0, sin(PI / 4 + i * PI / 2)) * 0.15, 0.008, 10)
	b.lathe("bucket_blue", [Vector2(0, 0.05), Vector2(0.15, 0.05), Vector2(0.165, 0.07), Vector2(0.2, 0.36), Vector2(0.215, 0.365),
			Vector2(0.215, 0.385), Vector2(0.19, 0.385), Vector2(0.185, 0.3)], Vector3.ZERO, 22)
	b.tube("steel", FurnitureBuilder.smooth([Vector3(-0.21, 0.36, 0), Vector3(-0.17, 0.52, -0.1), Vector3(0, 0.58, -0.14), Vector3(0.17, 0.52, -0.1), Vector3(0.21, 0.36, 0)], 4), 0.008, 6)
	b.cylinder("wood", 0.016, 0.12, Vector3(-0.06, 0.58, -0.14), 0.004, 8, Vector3(0, 0, -90))
	b.box("accent_mustard", Vector3(0.24, 0.13, 0.12), Vector3(0, 0.41, -0.14), 0.02, Vector3.ZERO, Vector2(1.15, 1.2))
	return b.build()


static func cleaning_suds() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("water", 0.186, 0.02, Vector3(0, 0.3, 0), 0.002, 22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 16:
		var angle := rng.randf_range(0, TAU)
		var out := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.02, 0.15)
		var radius := rng.randf_range(0.025, 0.055)
		b.lathe("foam", [Vector2(radius, 0), Vector2(radius * 0.9, radius * 0.5), Vector2(radius * 0.5, radius * 0.88), Vector2(0, radius)], out + Vector3(0, 0.312, 0), 10)
	return b.build()


static func wet_floor_sign() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.36, 0.4))
	for side: float in [-1.0, 1.0]:
		b.box("accent_mustard", Vector3(0.32, 0.64, 0.018), Vector3(0, 0.32, side * 0.1), 0.008, Vector3(-side * 17, 0, 0), Vector2(0.75, 1.0))
	b.box("plastic_dark", Vector3(0.14, 0.03, 0.04), Vector3(0, 0.635, 0), 0.008)
	return b.build()


# --- ServerRoom ---

const RACK := Vector3(0.72, 2.1, 0.92)


static func server_rack() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.8, 1.05))
	b.box("server_dark", RACK, Vector3(0, RACK.y / 2, 0), 0.012)
	b.box("metal_green", Vector3(0.7, 0.05, 0.9), Vector3(0, 2.11, 0), 0.01)
	for x: float in [-0.335, 0.335]:
		b.box("metal_light", Vector3(0.035, 2.0, 0.02), Vector3(x, 1.04, 0.466), 0.004)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var y := 0.14
	while y < 1.92:
		var height: float = [0.085, 0.085, 0.13, 0.175][rng.randi_range(0, 3)]
		b.box("plastic_dark", Vector3(0.62, height - 0.014, 0.02), Vector3(0, y + height / 2, 0.468), 0.004)
		for i in 5:
			b.box("server_dark", Vector3(0.05, height * 0.35, 0.004), Vector3(-0.05 + i * 0.066, y + height * 0.5, 0.479), 0.0)
		b.box("steel", Vector3(0.012, height * 0.6, 0.014), Vector3(0.29, y + height / 2, 0.483), 0.002)
		y += height
	return b.build()


## Little lights for on a rack. Same origin as the rack.
static func server_leds() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for row in 15:
		for column in rng.randi_range(2, 5):
			b.picture("led_blink", Vector2(0.03, 0.018), Vector3(-0.27 + column * 0.042, 0.2 + row * 0.115, 0.483),
					Vector3.ZERO, Rect2(rng.randf(), rng.randf(), 0, 0))
	b.picture("led_blink", Vector2(0.5, 0.016), Vector3(0, 1.98, 0.483), Vector3.ZERO, Rect2(0.1, 0.1, 0, 0))
	return b.build()


## The rack where the AI lives: a flat cabinet. The face goes on it as a screen.
static func server_core() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.2, 1.1))
	b.box("server_dark", Vector3(1.1, 2.3, 0.96), Vector3(0, 1.15, 0), 0.03)
	b.box("glow_teal", Vector3(1.0, 0.012, 0.01), Vector3(0, 0.98, 0.482), 0.0)
	b.box("glow_teal", Vector3(1.0, 0.012, 0.01), Vector3(0, 2.12, 0.482), 0.0)
	_print(b, Vector2(0.62, 0.44), Vector3(-0.14, 0.68, 0.4835), TERMINAL, Vector3.ZERO, "floor_screens")
	for i in 7:
		b.box("plastic_dark", Vector3(0.9, 0.02, 0.012), Vector3(0, 0.12 + i * 0.045, 0.482), 0.002)
	b.box("steel", Vector3(0.12, 0.3, 0.012), Vector3(0.36, 0.72, 0.482), 0.004)
	for i in 4:
		b.cylinder("plastic_dark", 0.026, 0.1, Vector3(-0.3 + i * 0.2, 2.3, -0.2), 0.004, 8)
	return b.build()


static func server_cooling() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.1, 1.0))
	b.box("frosting", Vector3(1.0, 1.9, 0.8), Vector3(0, 0.96, 0), 0.03)
	for i in 14:
		b.box("metal_green", Vector3(0.8, 0.022, 0.03), Vector3(0, 0.2 + i * 0.055, 0.405), 0.004, Vector3(35, 0, 0))
	_print(b, Vector2(0.56, 0.24), Vector3(-0.1, 1.42, 0.4025), COOLING, Vector3.ZERO, "floor_screens")
	b.box("accent_blue", Vector3(0.96, 0.08, 0.01), Vector3(0, 1.7, 0.402), 0.0)
	b.cylinder("chrome", 0.04, 0.02, Vector3(0.34, 1.42, 0.402), 0.006, 14, Vector3(90, 0, 0))
	for x: float in [-0.25, 0.25]:
		b.cylinder("metal_light", 0.14, 0.12, Vector3(x, 1.9, -0.05), 0.012, 18)
	return b.build()


## Rolling table with screen and keyboard for maintenance.
static func server_console() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.8, 0.6))
	b.box("steel", Vector3(0.7, 0.03, 0.5), Vector3(0, 0.95, 0), 0.008)
	b.box("steel", Vector3(0.66, 0.025, 0.46), Vector3(0, 0.2, 0), 0.008)
	for x: float in [-0.31, 0.31]:
		for z: float in [-0.21, 0.21]:
			b.box("metal_light", Vector3(0.03, 0.88, 0.03), Vector3(x, 0.5, z), 0.004)
			b.cylinder("plastic_dark", 0.035, 0.03, Vector3(x, 0.035, z - 0.015), 0.006, 10, Vector3(90, 0, 0))
	b.box("plastic_dark", Vector3(0.5, 0.36, 0.04), Vector3(0, 1.22, -0.1), 0.012, Vector3(-8, 0, 0))
	b.box("plastic_dark", Vector3(0.08, 0.1, 0.05), Vector3(0, 1.01, -0.1), 0.008)
	_print(b, Vector2(0.45, 0.31), Vector3(0, 1.223, -0.0785), TERMINAL, Vector3(-8, 0, 0), "floor_screens")
	b.box("plastic_beige", Vector3(0.4, 0.02, 0.14), Vector3(0, 0.976, 0.13), 0.006, Vector3(3, 0, 0))
	b.box("plastic_dark", Vector3(0.36, 0.006, 0.1), Vector3(0, 0.989, 0.13), 0.0, Vector3(3, 0, 0))
	b.box("cardboard", Vector3(0.34, 0.2, 0.3), Vector3(-0.08, 0.32, 0), 0.005, Vector3(0, 8, 0))
	return b.build()


## Cables over the floor, seen from the door towards the racks.
static func server_cables() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var colors := ["accent_blue", "accent_mustard", "plastic_dark", "accent_teal", "plastic_dark", "accent_blue"]
	for i in 6:
		var shift := i * 0.035
		b.tube(colors[i], FurnitureBuilder.smooth([Vector3(-0.9 + shift, 0.02, -1.0), Vector3(-0.7 + shift * 1.5, 0.014, -0.4 + 0.06 * (i % 3)),
				Vector3(-0.1, 0.014 + 0.008 * i, -0.05 + shift * 2.0), Vector3(0.5, 0.014, 0.25 - shift * 1.4), Vector3(0.9 - shift, 0.02, 0.9)], 6), 0.013, 6)
	b.box("plastic_dark", Vector3(0.12, 0.05, 0.3), Vector3(-0.06, 0.025, 0.08), 0.01, Vector3(0, -65, 0))
	# A loop nobody dared to cut.
	var loop := PackedVector3Array()
	for i in 19:
		loop.append(Vector3(0.55 + cos(i * 0.7) * (0.2 + 0.004 * i), 0.016 + i * 0.002, -0.35 + sin(i * 0.7) * 0.2))
	b.tube("accent_mustard", loop, 0.011, 5)
	return b.build()


## Cable tray of 4 m along the wall, with bundles hanging down. Origin is the middle.
static func cable_tray() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for z: float in [-0.14, 0.14]:
		b.box("metal_light", Vector3(4.0, 0.06, 0.02), Vector3(0, 0, z), 0.004)
	for i in 14:
		b.box("metal_light", Vector3(0.025, 0.015, 0.28), Vector3(-1.95 + i * 0.3, -0.02, 0), 0.002)
	var colors := ["plastic_dark", "accent_blue", "plastic_dark", "accent_teal", "accent_mustard"]
	for i in 5:
		b.tube(colors[i], FurnitureBuilder.smooth([Vector3(-2.0, 0.01, -0.09 + i * 0.045), Vector3(-0.6, 0.02, -0.07 + i * 0.04), Vector3(0.7, 0.01, -0.1 + i * 0.045), Vector3(2.0, 0.015, -0.08 + i * 0.04)], 4), 0.018, 6)
	for i in 5:
		var x := -1.7 + i * 0.78
		b.tube(colors[(i + 1) % 5], FurnitureBuilder.smooth([Vector3(x, 0.02, 0), Vector3(x + 0.06, -0.12, 0.06), Vector3(x + 0.05, -0.34, 0.02)], 3), 0.022, 6)
	return b.build()


## Floor tile lying next to it, with a hole full of cables.
static func open_floor_tile() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("server_dark", Vector3(0.6, 0.006, 0.6), Vector3(0, 0.006, 0), 0.0)
	b.box("metal_light", Vector3(0.64, 0.016, 0.03), Vector3(0, 0.01, -0.31), 0.004)
	b.box("metal_light", Vector3(0.64, 0.016, 0.03), Vector3(0, 0.01, 0.31), 0.004)
	b.box("metal_light", Vector3(0.03, 0.016, 0.64), Vector3(-0.31, 0.01, 0), 0.004)
	b.box("metal_light", Vector3(0.03, 0.016, 0.64), Vector3(0.31, 0.01, 0), 0.004)
	for i in 5:
		b.tube(["accent_blue", "accent_mustard", "accent_teal", "plastic_dark", "accent_blue"][i], FurnitureBuilder.smooth([Vector3(-0.29, 0.016, -0.2 + i * 0.09), Vector3(0, 0.03, -0.12 + i * 0.06), Vector3(0.29, 0.016, -0.22 + i * 0.1)], 4), 0.013, 6)
	b.box("metal_light", Vector3(0.6, 0.035, 0.6), Vector3(0.62, 0.045, 0.16), 0.006, Vector3(0, 14, 5))
	return b.build()


# --- SmokingBalcony ---

## Railing of 2 m along the x axis.
static func balcony_rail() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_light", Vector3(2.0, 0.05, 0.08), Vector3(0, 1.04, 0), 0.014)
	b.box("metal_green", Vector3(2.0, 0.035, 0.035), Vector3(0, 0.14, 0), 0.006)
	b.box("metal_green", Vector3(0.06, 1.02, 0.06), Vector3(-0.97, 0.51, 0), 0.01)
	for i in 13:
		b.box("metal_green", Vector3(0.018, 0.88, 0.018), Vector3(-0.83 + i * 0.145, 0.58, 0), 0.0)
	return b.build()


## Ashtray on a pole, more than full.
static func ashtray() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.42, 0.42))
	b.lathe("steel", [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.17, 0.016), Vector2(0.05, 0.05), Vector2(0.045, 0.62),
			Vector2(0.09, 0.66), Vector2(0.16, 0.7), Vector2(0.165, 0.8), Vector2(0.145, 0.8), Vector2(0.14, 0.76), Vector2(0, 0.76)], Vector3.ZERO, 20)
	b.lathe("concrete", [Vector2(0.143, 0.765), Vector2(0.09, 0.8), Vector2(0, 0.81)], Vector3.ZERO, 14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 26:
		var angle := rng.randf_range(0, TAU)
		var out := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.02, 0.12)
		var base := out + Vector3(0, 0.79, 0)
		if i > 18:
			base = Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.2, 0.42) + Vector3(0, 0.016, 0)
		var lean := Vector3(rng.randf_range(20, 80), rng.randf_range(0, 360), 0) if i <= 18 else Vector3(90, rng.randf_range(0, 360), 0)
		b.cylinder("paper", 0.007, 0.05, base, 0.001, 6, lean)
		b.cylinder("accent_mustard", 0.0075, 0.018, base, 0.001, 6, lean)
	for i in 2:
		b.cylinder("led_amber", 0.0075, 0.006, Vector3(0.03 - i * 0.08, 0.84, 0.04), 0.001, 6)
	return b.build()


static func sand_bucket() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.4, 0.4))
	b.lathe("metal_light", [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.3), Vector2(0.18, 0.3), Vector2(0.18, 0.32), Vector2(0.16, 0.32), Vector2(0.155, 0.27)], Vector3.ZERO, 18)
	b.cylinder("cardboard", 0.156, 0.02, Vector3(0, 0.255, 0), 0.004, 18)
	for i in 7:
		b.cylinder("paper", 0.008, 0.06, Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.018 * i + Vector3(0, 0.27, 0), 0.001, 6, Vector3(i * 9.0 - 20.0, i * 60.0, 0))
	return b.build()


static func bench() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.7, 0.55))
	for i in 4:
		b.box("wood", Vector3(1.6, 0.035, 0.095), Vector3(0, 0.44, -0.165 + i * 0.11), 0.008)
	for x: float in [-0.6, 0.6]:
		b.box("metal_green", Vector3(0.05, 0.04, 0.42), Vector3(x, 0.405, 0), 0.006)
		for z: float in [-0.16, 0.16]:
			b.box("metal_green", Vector3(0.045, 0.4, 0.045), Vector3(x, 0.2, z), 0.006)
	return b.build()


## Outdoor unit of the air handling.
static func air_unit() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.5, 1.0))
	for x: float in [-0.55, 0.55]:
		b.box("wood_edge", Vector3(0.1, 0.1, 0.8), Vector3(x, 0.05, 0), 0.006)
	b.box("metal_light", Vector3(1.4, 0.85, 0.8), Vector3(0, 0.53, 0), 0.02)
	for i in 9:
		b.box("server_dark", Vector3(0.56, 0.03, 0.02), Vector3(-0.33, 0.24 + i * 0.07, 0.402), 0.0)
	b.cylinder("server_dark", 0.3, 0.02, Vector3(0.33, 0.53, 0.396), 0.004, 26, Vector3(90, 0, 0))
	for i in 5:
		b.box("metal_green_light", Vector3(0.09, 0.26, 0.012), Vector3(0.33, 0.53, 0.418) + Vector3(0, 0.14, 0).rotated(Vector3.BACK, TAU * i / 5), 0.003, Vector3(0, 0, 72.0 * i))
	b.cylinder("server_dark", 0.28, 0.02, Vector3(0, 0.955, 0), 0.004, 26)
	b.lathe("metal_light", [Vector2(0.3, 0), Vector2(0.31, 0.03), Vector2(0.28, 0.03), Vector2(0.28, 0.0)], Vector3(0, 0.955, 0), 26)
	for i in 4:
		b.box("metal_light", Vector3(0.58, 0.008, 0.012), Vector3(0, 0.984, 0), 0.0, Vector3(0, 45.0 * i, 0))
	return b.build()


## Grate of 1.2 x 1.2 m. Lies loose in its frame.
static func loose_grate() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for side: float in [-0.585, 0.585]:
		b.box("steel", Vector3(1.2, 0.035, 0.03), Vector3(0, 0, side), 0.004)
		b.box("steel", Vector3(0.03, 0.035, 1.2), Vector3(side, 0, 0), 0.004)
	for i in 15:
		b.box("steel", Vector3(0.012, 0.03, 1.16), Vector3(-0.51 + i * 0.073, 0, 0), 0.0)
	for i in 5:
		b.box("steel", Vector3(1.16, 0.012, 0.014), Vector3(0, 0.008, -0.4 + i * 0.2), 0.0)
	return b.build()


## The hole under the grate.
static func loose_grate_pit() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.picture("server_dark", Vector2(1.24, 1.24), Vector3(0, 0.008, 0), Vector3(-90, 0, 0))
	b.picture("accent_mustard", Vector2(1.5, 0.08), Vector3(0, 0.01, 0.71), Vector3(-90, 0, 0))
	b.picture("accent_mustard", Vector2(1.5, 0.08), Vector3(0, 0.01, -0.71), Vector3(-90, 0, 0))
	b.picture("accent_mustard", Vector2(0.08, 1.34), Vector3(-0.71, 0.01, 0), Vector3(-90, 0, 0))
	b.picture("accent_mustard", Vector2(0.08, 1.34), Vector3(0.71, 0.01, 0), Vector3(-90, 0, 0))
	return b.build()


static func wall_lamp() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green", Vector3(0.14, 0.2, 0.05), Vector3(0, 0, 0.025), 0.01)
	b.lathe("glow_warm", [Vector2(0, -0.12), Vector2(0.06, -0.1), Vector2(0.075, 0), Vector2(0.06, 0.06)], Vector3(0, 0, 0.12), 14)
	b.cylinder("metal_green", 0.1, 0.04, Vector3(0, 0.05, 0.12), 0.01, 16)
	return b.build()


# --- Security ---

## Nine screens on a rack on the wall. Origin is the middle.
static func monitor_wall() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green", Vector3(3.5, 1.9, 0.04), Vector3(0, 0, -0.03), 0.01)
	for i in 9:
		var column := i % 3
		var row := i / 3
		var center := Vector3(-1.13 + column * 1.13, 0.61 - row * 0.61, 0.05)
		b.box("server_dark", Vector3(1.09, 0.58, 0.1), center, 0.016)
		_print(b, Vector2(1.02, 0.52), center + Vector3(0, 0, 0.052), Rect2(column * 192, 512 + row * 144, 192, 144), Vector3.ZERO, "floor_screens")
	return b.build()


static func guard_console() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.5, 0.9))
	b.box("plastic_dark", Vector3(2.4, 0.04, 0.8), Vector3(0, 0.74, 0), 0.012)
	for x: float in [-1.12, 1.12]:
		b.box("metal_green", Vector3(0.08, 0.72, 0.72), Vector3(x, 0.36, 0), 0.012)
	b.box("metal_green", Vector3(2.2, 0.4, 0.03), Vector3(0, 0.5, -0.3), 0.006)
	# Slanted panel with buttons, sliders and a microphone.
	b.box("metal_green", Vector3(1.5, 0.07, 0.34), Vector3(0, 0.81, -0.16), 0.014, Vector3(18, 0, 0))
	b.origin = FurnitureBuilder.pose(Vector3(0, 0.848, -0.147), Vector3(18, 0, 0))
	for row in 3:
		for column in 12:
			var color: String = ["plastic_key", "plastic_key", "accent_mustard", "plastic_key", "accent_teal"][(row * 5 + column * 3) % 5]
			b.box("led_green" if (row * 7 + column) % 11 == 0 else color, Vector3(0.036, 0.014, 0.036), Vector3(-0.66 + column * 0.056, 0, -0.09 + row * 0.06), 0.004)
	for i in 5:
		b.box("server_dark", Vector3(0.012, 0.004, 0.2), Vector3(0.12 + i * 0.07, 0, -0.02), 0.0)
		b.box("chrome", Vector3(0.036, 0.022, 0.02), Vector3(0.12 + i * 0.07, 0.008, -0.08 + 0.035 * (i * 2 % 5)), 0.004)
	b.cylinder("plastic_dark", 0.03, 0.03, Vector3(0.62, -0.005, 0), 0.006, 12)
	b.tube("chrome", FurnitureBuilder.smooth([Vector3(0.62, 0.02, 0), Vector3(0.62, 0.16, 0.02), Vector3(0.58, 0.22, 0.1)], 4), 0.006, 6)
	b.cylinder("plastic_dark", 0.02, 0.05, Vector3(0.578, 0.215, 0.09), 0.006, 10, Vector3(65, -20, 0))
	b.origin = Transform3D.IDENTITY
	_mug(b, Vector3(-0.95, 0.76, 0.12), "accent_mustard")
	_mug(b, Vector3(-1.05, 0.76, 0.22))
	b.cylinder("frosting", 0.1, 0.01, Vector3(0.98, 0.76, 0.12), 0.004, 16)
	# Doughnut, half.
	b.lathe("cake_brown", [Vector2(0.02, 0.01), Vector2(0.03, 0.0), Vector2(0.055, 0.0), Vector2(0.065, 0.016), Vector2(0.05, 0.034), Vector2(0.03, 0.034), Vector2(0.02, 0.01)], Vector3(0.98, 0.77, 0.12), 14)
	b.box("paper", Vector3(0.2, 0.004, 0.28), Vector3(-0.62, 0.763, 0.22), 0.0, Vector3(0, 14, 0))
	return b.build()


## Counter with a high front. The front is +Z.
static func reception_desk() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.5, 0.95))
	b.box("plastic_dark", Vector3(2.3, 0.08, 0.66), Vector3(0, 0.04, 0.02), 0.006)
	b.box("metal_green", Vector3(2.4, 0.96, 0.08), Vector3(0, 0.56, 0.32), 0.012)
	for i in 6:
		b.box("wood", Vector3(0.385, 0.84, 0.02), Vector3(-0.985 + i * 0.394, 0.56, 0.366), 0.006)
	b.box("wood_edge", Vector3(2.5, 0.05, 0.36), Vector3(0, 1.08, 0.26), 0.012)
	b.box("wood", Vector3(2.4, 0.04, 0.66), Vector3(0, 0.74, -0.05), 0.01)
	for x: float in [-1.17, 1.17]:
		b.box("metal_green", Vector3(0.05, 1.0, 0.72), Vector3(x, 0.54, -0.02), 0.01)
	b.box("glow_teal", Vector3(2.3, 0.014, 0.012), Vector3(0, 0.11, 0.372), 0.0)
	return b.build()


## Things on the counter. Origin is the middle of the counter on the floor.
static func reception_items() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	# Visitors' book, bell and a tray of lost passes.
	b.box("accent_teal", Vector3(0.36, 0.02, 0.26), Vector3(-0.55, 1.116, 0.26), 0.005, Vector3(0, 6, 0))
	b.box("paper", Vector3(0.32, 0.016, 0.23), Vector3(-0.55, 1.128, 0.26), 0.002, Vector3(0, 6, 0))
	b.lathe("brass", [Vector2(0.05, 0), Vector2(0.052, 0.014), Vector2(0.04, 0.04), Vector2(0.01, 0.052), Vector2(0.01, 0.062), Vector2(0, 0.064)], Vector3(-0.1, 1.106, 0.3), 16)
	b.box("cardboard", Vector3(0.3, 0.09, 0.2), Vector3(0.62, 1.15, 0.26), 0.004, Vector3(0, -8, 0))
	for i in 5:
		_old_print(b, Vector2(0.07, 0.095), Vector3(0.54 + i * 0.04, 1.2 + 0.002 * i, 0.26 + 0.02 * (i % 2)), Rect2(320, 144, 96, 128), Vector3(-80, i * 25.0 - 40.0, 0))
	# Torch and phone on the worktop.
	b.cylinder("plastic_dark", 0.02, 0.2, Vector3(0.5, 0.782, -0.16), 0.004, 10, Vector3(0, 20, 90))
	b.box("plastic_beige", Vector3(0.18, 0.05, 0.2), Vector3(-0.8, 0.79, -0.12), 0.012)
	b.box("plastic_beige", Vector3(0.05, 0.03, 0.2), Vector3(-0.85, 0.83, -0.12), 0.012)
	return b.build()


## Open key cabinet. Origin is the middle of the back.
static func key_cabinet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green", Vector3(0.94, 1.04, 0.02), Vector3(0, 0, 0.01), 0.004)
	for x: float in [-0.46, 0.46]:
		b.box("metal_green_light", Vector3(0.02, 1.04, 0.13), Vector3(x, 0, 0.065), 0.004)
	for y: float in [-0.51, 0.51]:
		b.box("metal_green_light", Vector3(0.94, 0.02, 0.13), Vector3(0, y, 0.065), 0.004)
	for row in 5:
		b.box("wood", Vector3(0.86, 0.04, 0.014), Vector3(0, 0.4 - row * 0.19, 0.026), 0.002)
	return b.build()


## Little door of the key cabinet; the hinge is the origin, sticks out towards +X.
static func key_cabinet_door() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green_light", Vector3(0.92, 1.04, 0.02), Vector3(0.46, 0, 0), 0.006)
	b.box("paper", Vector3(0.4, 0.3, 0.004), Vector3(0.46, 0.2, 0.012), 0.0)
	b.cylinder("chrome", 0.018, 0.014, Vector3(0.86, 0, 0.01), 0.004, 10, Vector3(90, 0, 0))
	return b.build()


static func keys() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var tags := ["accent_mustard", "accent_teal", "accent_blue", "paper"]
	for row in 5:
		for column in 8:
			if (row * 8 + column) % 7 == 3:
				continue # gone, and nobody who knows
			var hook := Vector3(-0.37 + column * 0.106, 0.4 - row * 0.19, 0.045)
			b.cylinder("chrome", 0.004, 0.03, hook + Vector3(0, 0, -0.012), 0.001, 6, Vector3(90, 0, 0))
			b.box(tags[(row + column * 3) % 4], Vector3(0.045, 0.045, 0.006), hook + Vector3(0, -0.035, 0.006), 0.002, Vector3(0, 0, 6.0 * (column % 3) - 6.0))
			b.box("brass", Vector3(0.012, 0.075, 0.005), hook + Vector3(0.006, -0.09, 0.006), 0.001, Vector3(0, 0, 5.0 * (column % 2)))
	return b.build()


## Notice board with a wanted notice. Origin is the middle.
static func notice_board() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("wood_edge", Vector3(1.5, 1.0, 0.03), Vector3.ZERO, 0.01)
	b.box("cardboard", Vector3(1.42, 0.92, 0.006), Vector3(0, 0, 0.015), 0.0)
	_print(b, Vector2(0.52, 0.74), Vector3(-0.36, 0.02, 0.021), WANTED, Vector3(0, 0, 2))
	_print(b, Vector2(0.42, 0.315), Vector3(0.32, 0.2, 0.021), ROSTER, Vector3(0, 0, -3))
	_old_print(b, Vector2(0.24, 0.3), Vector3(0.2, -0.2, 0.021), Rect2(192, 0, 128, 160), Vector3(0, 0, 4))
	_old_print(b, Vector2(0.18, 0.24), Vector3(0.5, -0.18, 0.021), Rect2(320, 144, 96, 128), Vector3(0, 0, -5))
	for pin: Vector3 in [Vector3(-0.36, 0.35, 0.03), Vector3(0.32, 0.33, 0.03), Vector3(0.2, -0.08, 0.03), Vector3(0.5, -0.09, 0.03)]:
		b.cylinder("accent_mustard", 0.014, 0.01, pin, 0.003, 10, Vector3(90, 0, 0))
	return b.build()


static func coat_stand() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.55, 0.55))
	b.cylinder("plastic_dark", 0.2, 0.03, Vector3.ZERO, 0.01, 18)
	b.cylinder("metal_light", 0.02, 1.72, Vector3(0, 0.03, 0), 0.004, 10)
	for i in 4:
		var out := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
		b.tube("metal_light", FurnitureBuilder.smooth([Vector3(0, 1.62, 0), Vector3(0, 1.64, 0) + out * 0.12, Vector3(0, 1.74, 0) + out * 0.17], 3), 0.01, 6)
	# Uniform jacket and cap.
	b.cushion("accent_blue", Vector3(0.42, 0.8, 0.16), Vector3(0.05, 1.22, 0.12), 0.06, Vector3(4, 25, 0))
	b.cushion("accent_blue", Vector3(0.12, 0.62, 0.12), Vector3(0.27, 1.22, 0.04), 0.05, Vector3(0, 25, 6))
	b.box("brass", Vector3(0.05, 0.05, 0.01), Vector3(0.0, 1.42, 0.225), 0.004, Vector3(0, 25, 0))
	b.lathe("accent_blue", [Vector2(0.09, 0), Vector2(0.095, 0.05), Vector2(0.13, 0.08), Vector2(0.1, 0.1), Vector2(0, 0.11)], Vector3(0, 1.72, 0), 16)
	b.box("plastic_dark", Vector3(0.16, 0.012, 0.09), Vector3(0.02, 1.728, 0.11), 0.005, Vector3(10, 10, 0))
	return b.build()


# --- Corridor ---

## Lift portal, 3 m wide and 2.5 m high. The doors are separate parts.
static func lift_frame() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("server_dark", Vector3(2.0, 2.2, 0.03), Vector3(0, 1.1, 0.0), 0.0)
	for x: float in [-1.22, 1.22]:
		b.box("metal_light", Vector3(0.48, 2.5, 0.22), Vector3(x, 1.25, 0.03), 0.02)
		b.box("steel", Vector3(0.06, 2.2, 0.26), Vector3(x - signf(x) * 0.22, 1.1, 0.04), 0.01)
	b.box("metal_light", Vector3(2.0, 0.34, 0.22), Vector3(0, 2.35, 0.03), 0.02)
	b.box("server_dark", Vector3(0.7, 0.2, 0.02), Vector3(0, 2.35, 0.145), 0.006)
	b.box("steel", Vector3(1.96, 0.02, 0.3), Vector3(0, 0.01, 0.1), 0.004)
	# Buttons: only down works.
	b.box("steel", Vector3(0.14, 0.32, 0.02), Vector3(1.24, 1.15, 0.145), 0.008)
	b.cylinder("plastic_dark", 0.035, 0.014, Vector3(1.24, 1.21, 0.15), 0.004, 14, Vector3(90, 0, 0))
	b.cylinder("glow_warm", 0.035, 0.014, Vector3(1.24, 1.1, 0.15), 0.004, 14, Vector3(90, 0, 0))
	return b.build()


static func lift_door() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("steel", Vector3(0.97, 2.16, 0.05), Vector3(0, 1.1, 0), 0.008)
	for y: float in [0.62, 1.58]:
		b.box("metal_light", Vector3(0.78, 0.84, 0.012), Vector3(0, y, 0.026), 0.005)
	return b.build()


## Free-standing frame for a poster of 0.9 x 1.2 m, on legs at the bottom.
static func display_stand() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.15, 0.45))
	for x: float in [-0.52, 0.52]:
		b.box("metal_light", Vector3(0.05, 1.86, 0.06), Vector3(x, 0.93, 0), 0.01)
		b.box("plastic_dark", Vector3(0.08, 0.03, 0.36), Vector3(x, 0.015, 0), 0.008)
	b.box("server_dark", Vector3(1.0, 1.3, 0.04), Vector3(0, 1.17, 0), 0.008)
	b.box("metal_light", Vector3(1.04, 0.05, 0.06), Vector3(0, 1.85, 0), 0.01)
	b.box("metal_light", Vector3(1.04, 0.05, 0.06), Vector3(0, 0.5, 0), 0.01)
	return b.build()


## Pendant lamp above a table. Origin is the bottom of the shade.
static func pendant_lamp() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.lathe("accent_mustard", [Vector2(0.23, 0.0), Vector2(0.2, 0.06), Vector2(0.09, 0.16), Vector2(0.04, 0.2), Vector2(0, 0.205)], Vector3.ZERO, 22)
	b.lathe("glow_warm", [Vector2(0.0, 0.005), Vector2(0.21, 0.01)], Vector3.ZERO, 18)
	b.lathe("glow_warm", [Vector2(0.224, -0.004), Vector2(0.236, -0.004), Vector2(0.236, 0.012), Vector2(0.222, 0.012)], Vector3.ZERO, 22)
	b.cylinder("plastic_dark", 0.006, 0.5, Vector3(0, 0.2, 0), 0.001, 5)
	return b.build()


## Frame of 2 m wide and 2.25 m high in a high wall 0.25 m thick.
static func door_frame() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for x: float in [-1.0, 1.0]:
		b.box("metal_light", Vector3(0.08, 2.25, 0.33), Vector3(x, 1.125, 0), 0.012)
	b.box("metal_light", Vector3(2.08, 0.08, 0.33), Vector3(0, 2.25, 0), 0.012)
	b.box("plastic_dark", Vector3(1.96, 0.008, 0.25), Vector3(0, 0.004, 0), 0.0)
	return b.build()


## The same for a low wall: only the posts and the threshold.
static func door_frame_low() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for x: float in [-1.0, 1.0]:
		b.box("metal_light", Vector3(0.08, 1.36, 0.33), Vector3(x, 0.68, 0), 0.012)
	b.box("plastic_dark", Vector3(1.96, 0.008, 0.25), Vector3(0, 0.004, 0), 0.0)
	return b.build()


# --- Broom closet ---

## Exactly wide enough for a broom, a mop and one colleague.
static func broom_closet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.98, 0.7))
	b.box("plastic_dark", Vector3(0.92, 0.06, 0.6), Vector3(0, 0.03, 0), 0.006)
	b.box("server_dark", Vector3(0.94, 2.0, 0.02), Vector3(0, 1.06, -0.31), 0.004)
	for x: float in [-0.47, 0.47]:
		b.box("metal_green", Vector3(0.025, 2.04, 0.64), Vector3(x, 1.06, 0), 0.006)
	b.box("metal_green", Vector3(0.965, 0.03, 0.66), Vector3(0, 2.09, 0), 0.008)
	# What is supposed to stand there.
	b.cylinder("wood", 0.013, 1.5, Vector3(-0.38, 0.2, -0.2), 0.002, 8, Vector3(0, 0, 3))
	b.box("accent_mustard", Vector3(0.12, 0.16, 0.26), Vector3(-0.375, 0.15, -0.18), 0.01, Vector3.ZERO, Vector2(0.6, 0.9))
	b.cylinder("accent_blue", 0.012, 1.4, Vector3(0.38, 0.2, -0.2), 0.002, 8, Vector3(0, 0, -3))
	b.lathe("paper", [Vector2(0.08, 0), Vector2(0.09, 0.03), Vector2(0.05, 0.13), Vector2(0.015, 0.17)], Vector3(0.375, 0.07, -0.18), 10)
	# And what ended up on top.
	b.box("cardboard", Vector3(0.42, 0.2, 0.34), Vector3(-0.18, 2.205, -0.04), 0.004, Vector3(0, 9, 0))
	b.lathe("bucket_blue", [Vector2(0.09, 0), Vector2(0.13, 0.2), Vector2(0.14, 0.2), Vector2(0.125, 0.19), Vector2(0.085, 0.015)], Vector3(0.27, 2.105, 0.02), 14)
	return b.build()


## The hinge is the origin, sticks out towards +X.
static func broom_closet_door() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green_light", Vector3(0.92, 1.98, 0.025), Vector3(0.46, 1.07, 0), 0.008)
	b.box("server_dark", Vector3(0.7, 0.29, 0.006), Vector3(0.46, 1.52, 0.015), 0.003)
	for i in 5:
		b.box("metal_green", Vector3(0.5, 0.018, 0.012), Vector3(0.46, 0.3 + i * 0.045, 0.014), 0.003, Vector3(24, 0, 0))
	b.box("chrome", Vector3(0.022, 0.16, 0.035), Vector3(0.84, 1.02, 0.03), 0.008)
	return b.build()
