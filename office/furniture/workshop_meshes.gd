class_name WorkshopMeshes
extends RefCounted
## Ontwerp van de spullen in de werkplaats van de klusjesman. bake_workshop_meshes.gd
## slaat het resultaat op in meshes/. Voorkant is +Z.

const BENCH_TOP := 0.9


## Naam van het meshbestand -> functie die het bouwt.
static func all() -> Dictionary[String, Callable]:
	return {
		"workbench": workbench,
		"tool_board": tool_board,
		"storage_rack": storage_rack,
		"rejected_bin": rejected_bin,
		"rejected_spring": rejected_spring,
		"lunch_crate": lunch_crate,
		"warning_board": warning_board,
		"work_lamp": work_lamp,
		"wall_calendar": wall_calendar,
		"workshop_door_frame": workshop_door_frame,
		"curtain_strip": curtain_strip,
	}


static func _shade(b: FurnitureBuilder, size: Vector2) -> void:
	b.picture("floor_shade", size * 1.35, Vector3(0, 0.014, 0), Vector3(-90, 0, 0))


## Plat rondje dat naar voren kijkt.
static func _disc(b: FurnitureBuilder, material: String, radius: float, depth: float, center: Vector3) -> void:
	b.cylinder(material, radius, depth, center, 0.001, 16, Vector3(90, 0, 0))


## Werkbank van 2,1 m met lades, een bankschroef en wat er altijd op ligt.
static func workbench() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(2.1, 0.7))
	b.box("wood", Vector3(2.1, 0.07, 0.68), Vector3(0, BENCH_TOP - 0.035, 0), 0.012)
	b.box("wood_edge", Vector3(2.1, 0.05, 0.02), Vector3(0, BENCH_TOP - 0.045, 0.345), 0.004)
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.27, 0.27]:
			b.box("metal_green", Vector3(0.07, 0.83, 0.07), Vector3(x, 0.415, z), 0.008)
	b.box("metal_green", Vector3(1.96, 0.03, 0.56), Vector3(0, 0.2, 0), 0.006)
	# Lades, waarvan één niet meer dicht gaat.
	b.box("metal_green_light", Vector3(0.6, 0.5, 0.58), Vector3(0.62, 0.58, 0), 0.01)
	for i in 3:
		var out := 0.1 if i == 1 else 0.0
		b.box("metal_green", Vector3(0.54, 0.14, 0.03 + out), Vector3(0.62, 0.42 + i * 0.16, 0.3 + out / 2.0), 0.006)
		b.box("chrome", Vector3(0.18, 0.02, 0.02), Vector3(0.62, 0.45 + i * 0.16, 0.325 + out), 0.005)
	# Bankschroef.
	b.box("server_dark", Vector3(0.18, 0.06, 0.2), Vector3(0.78, 0.93, 0.18), 0.01)
	b.box("accent_blue", Vector3(0.16, 0.12, 0.07), Vector3(0.78, 1.01, 0.12), 0.012)
	b.box("accent_blue", Vector3(0.16, 0.12, 0.06), Vector3(0.78, 1.01, 0.26), 0.012)
	b.cylinder("chrome", 0.012, 0.24, Vector3(0.78, 0.99, 0.2), 0.002, 8, Vector3(90, 0, 0))
	b.cylinder("chrome", 0.008, 0.2, Vector3(0.68, 0.99, 0.42), 0.002, 6, Vector3(0, 0, -90))
	# Onderin: emmers verf en een doos.
	b.box("cardboard", Vector3(0.42, 0.28, 0.4), Vector3(-0.2, 0.355, 0), 0.006, Vector3(0, 7, 0))
	b.box("paper", Vector3(0.18, 0.09, 0.003), Vector3(-0.18, 0.36, 0.202), 0.0, Vector3(0, 7, 0))
	for x: float in [-0.78, -0.53]:
		b.cylinder("metal_light", 0.1, 0.22, Vector3(x, 0.215, 0.05), 0.006, 16)
		b.cylinder("accent_teal" if x < -0.6 else "accent_mustard", 0.102, 0.1, Vector3(x, 0.265, 0.05), 0.002, 16)
	# Op het blad: beker, rol tape, schroevendraaier, moeren.
	b.lathe("ceramic", [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.042, 0.006), Vector2(0.042, 0.095),
			Vector2(0.036, 0.095), Vector2(0.036, 0.075)], Vector3(0.42, BENCH_TOP, -0.12), 12)
	b.cylinder("coffee", 0.036, 0.004, Vector3(0.42, BENCH_TOP + 0.075, -0.12), 0.001, 12)
	b.lathe("accent_mustard", [Vector2(0.035, 0), Vector2(0.062, 0), Vector2(0.062, 0.045), Vector2(0.035, 0.045),
			Vector2(0.035, 0)], Vector3(0.2, BENCH_TOP, 0.17), 16)
	b.cylinder("accent_blue", 0.017, 0.11, Vector3(0.02, BENCH_TOP + 0.017, 0.2), 0.005, 8, Vector3(0, 0, 80))
	b.cylinder("chrome", 0.006, 0.15, Vector3(0.02, BENCH_TOP + 0.018, 0.2), 0.001, 6, Vector3(0, 0, -100))
	for i in 7:
		var place := Vector3(0.02 + (i * 37 % 11) * 0.022, BENCH_TOP, -0.08 + (i * 53 % 7) * 0.024)
		b.cylinder("steel", 0.012, 0.01, place, 0.001, 6)
	b.picture("paper", Vector2(0.21, 0.28), Vector3(0.12, BENCH_TOP + 0.002, -0.18), Vector3(-90, 12, 0))
	return b.build()


## Bord van 1,7 x 0,85 m. Elk gereedschap heeft een getekende omtrek, ook de
## steeksleutel. Die hangt er niet.
static func tool_board() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green", Vector3(1.7, 0.85, 0.03), Vector3.ZERO, 0.006)
	b.box("wood_edge", Vector3(1.76, 0.04, 0.05), Vector3(0, 0.44, 0), 0.006)
	b.box("wood_edge", Vector3(1.76, 0.04, 0.05), Vector3(0, -0.44, 0), 0.006)
	for layer: Array in [["paper", 0.017, 0.014], ["", 0.03, 0.0]]:
		var z: float = layer[1]
		var edge: float = layer[2]
		var flat: String = layer[0]
		var wood := flat if flat else "wood"
		var steel := flat if flat else "steel"
		var grip := flat if flat else "accent_mustard"
		var depth := 0.002 if flat else 0.022
		# Hamer.
		b.box(wood, Vector3(0.035 + edge * 2, 0.42 + edge * 2, depth), Vector3(-0.68, -0.06, z), 0.0)
		b.box(steel, Vector3(0.2 + edge * 2, 0.07 + edge * 2, depth), Vector3(-0.68, 0.17, z + 0.001), 0.0)
		# Zaag.
		b.box(steel, Vector3(0.5 + edge * 2, 0.13 + edge * 2, depth * 0.3), Vector3(-0.27, 0.22, z), 0.0, Vector3(0, 0, -6))
		b.box(grip, Vector3(0.13 + edge * 2, 0.17 + edge * 2, depth), Vector3(-0.49, 0.24, z + 0.001), 0.0, Vector3(0, 0, -6))
		# Drie schroevendraaiers.
		for i in 3:
			var x := -0.46 + i * 0.12
			b.box(grip, Vector3(0.04 + edge * 2, 0.13 + edge * 2, depth), Vector3(x, 0.0, z), 0.0)
			b.box(steel, Vector3(0.014 + edge * 2, 0.17 + edge * 2, depth), Vector3(x, -0.14, z), 0.0)
		# Tang.
		for side: float in [-1.0, 1.0]:
			b.box(grip, Vector3(0.03 + edge * 2, 0.24 + edge * 2, depth), Vector3(0.02 + side * 0.04, -0.14, z), 0.0, Vector3(0, 0, side * 14))
		b.box(steel, Vector3(0.07 + edge * 2, 0.12 + edge * 2, depth), Vector3(0.02, 0.02, z + 0.001), 0.0)
		# Waterpas.
		b.box(flat if flat else "accent_blue", Vector3(0.62 + edge * 2, 0.06 + edge * 2, depth), Vector3(0.44, 0.31, z), 0.0)
	# Hier hoort de steeksleutel. Alleen de omtrek is er nog.
	b.box("paper", Vector3(0.075, 0.42, 0.002), Vector3(0.5, -0.05, 0.017), 0.0, Vector3(0, 0, -20))
	b.box("metal_green", Vector3(0.05, 0.42, 0.002), Vector3(0.5, -0.05, 0.02), 0.0, Vector3(0, 0, -20))
	for end: float in [-1.0, 1.0]:
		var radius := 0.095 if end > 0.0 else 0.08
		var middle := Vector3(0.5, -0.05, 0) + Vector3(0, end * 0.23, 0).rotated(Vector3.BACK, deg_to_rad(-20))
		var mouth := Vector3(0, end * radius * 0.6, 0).rotated(Vector3.BACK, deg_to_rad(-20))
		_disc(b, "paper", radius, 0.002, middle + Vector3(0, 0, 0.018))
		_disc(b, "metal_green", radius - 0.014, 0.002, middle + Vector3(0, 0, 0.0205))
		b.box("paper", Vector3(0.07, radius, 0.002), middle + mouth * 0.95 + Vector3(0, 0, 0.0235), 0.0, Vector3(0, 0, -20))
		b.box("metal_green", Vector3(0.044, radius * 1.3, 0.002), middle + mouth * 1.25 + Vector3(0, 0, 0.0245), 0.0, Vector3(0, 0, -20))
	return b.build()


## Stellingkast van 1,6 m. Onderin is plaats voor twee bureaustoelen.
static func storage_rack() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(1.65, 0.65))
	for x: float in [-0.79, 0.79]:
		for z: float in [-0.25, 0.25]:
			b.box("accent_blue", Vector3(0.045, 1.95, 0.045), Vector3(x, 0.975, z), 0.004)
	for y: float in [0.09, 1.2, 1.68]:
		b.box("accent_mustard", Vector3(1.6, 0.05, 0.03), Vector3(0, y, 0.25), 0.004)
		b.box("accent_mustard", Vector3(1.6, 0.05, 0.03), Vector3(0, y, -0.25), 0.004)
		b.box("wood", Vector3(1.56, 0.025, 0.5), Vector3(0, y + 0.02, 0), 0.003)
	b.box("cardboard", Vector3(0.44, 0.3, 0.38), Vector3(-0.5, 1.385, 0), 0.006, Vector3(0, 5, 0))
	b.box("paper", Vector3(0.2, 0.1, 0.003), Vector3(-0.485, 1.38, 0.192), 0.0, Vector3(0, 5, 0))
	b.box("cardboard", Vector3(0.34, 0.24, 0.36), Vector3(-0.05, 1.355, 0), 0.006, Vector3(0, -6, 0))
	for i in 2:
		_bucket(b, "bucket_blue" if i == 0 else "metal_light", Vector3(0.32, 1.235 + i * 0.05, 0.0))
	_bucket(b, "accent_teal", Vector3(0.62, 1.235, 0.02))
	b.box("cardboard", Vector3(0.6, 0.26, 0.42), Vector3(0.35, 1.845, 0), 0.006, Vector3(0, -3, 0))
	b.box("paper", Vector3(0.24, 0.1, 0.003), Vector3(0.36, 1.84, 0.212), 0.0, Vector3(0, -3, 0))
	b.tube("plastic_dark", _coil(Vector3(-0.42, 1.73, 0), 0.17), 0.016, 6)
	return b.build()


static func _bucket(b: FurnitureBuilder, material: String, base: Vector3) -> void:
	b.lathe(material, [Vector2(0, 0), Vector2(0.095, 0), Vector2(0.13, 0.24), Vector2(0.14, 0.24),
			Vector2(0.125, 0.23), Vector2(0.09, 0.015), Vector2(0, 0.015)], base, 16)


static func _coil(center: Vector3, radius: float) -> PackedVector3Array:
	var points: PackedVector3Array = []
	for i in 49:
		var angle := TAU * i / 12.0
		points.append(center + Vector3(cos(angle) * radius, i * 0.0028, sin(angle) * radius))
	return points


## Open bak met een gestreepte rand.
static func rejected_bin() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("server_dark", Vector3(0.6, 0.02, 0.4), Vector3(0, 0.01, 0), 0.004)
	b.box("accent_mustard", Vector3(0.6, 0.15, 0.02), Vector3(0, 0.085, 0.2), 0.004)
	b.box("accent_mustard", Vector3(0.6, 0.15, 0.02), Vector3(0, 0.085, -0.2), 0.004)
	for x: float in [-0.29, 0.29]:
		b.box("accent_mustard", Vector3(0.02, 0.15, 0.4), Vector3(x, 0.085, 0), 0.004)
	for x: float in [-0.255, -0.215, 0.215, 0.255]:
		b.box("server_dark", Vector3(0.018, 0.13, 0.002), Vector3(x, 0.085, 0.211), 0.0, Vector3(0, 0, -20))
	return b.build()


## De gasveer van een bureaustoel, iets groter dan echt zodat je hem ziet
## liggen. Staat rechtop; nulpunt is de onderkant.
static func rejected_spring() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("plastic_dark", 0.05, 0.07, Vector3.ZERO, 0.008, 16)
	b.cylinder("accent_mustard", 0.053, 0.026, Vector3(0, 0.03, 0), 0.004, 16)
	b.cylinder("server_dark", 0.042, 0.2, Vector3(0, 0.07, 0), 0.004, 16)
	b.cylinder("chrome", 0.026, 0.17, Vector3(0, 0.27, 0), 0.003, 14)
	b.cylinder("plastic_dark", 0.045, 0.035, Vector3(0, 0.44, 0), 0.006, 16)
	# Waarschuwingssticker: gele driehoek met uitroepteken.
	b.origin = FurnitureBuilder.pose(Vector3(0, 0.17, 0.046))
	b.box("paper", Vector3(0.1, 0.115, 0.004), Vector3.ZERO, 0.0)
	for i in 6:
		b.box("note_yellow", Vector3(0.088 - i * 0.015, 0.0145, 0.004), Vector3(0, -0.042 + i * 0.0145, 0.002), 0.0)
	b.box("server_dark", Vector3(0.012, 0.036, 0.004), Vector3(0, -0.002, 0.004), 0.0)
	b.box("server_dark", Vector3(0.012, 0.01, 0.004), Vector3(0, -0.034, 0.004), 0.0)
	return b.build()


## Kratten met een radio en een broodtrommel. Hier houdt hij pauze.
static func lunch_crate() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.5, 0.8))
	for level in 2:
		var y := 0.04 + level * 0.36
		for i in 3:
			for side: float in [-1.0, 1.0]:
				b.box("wood", Vector3(0.44, 0.085, 0.02), Vector3(0, y + 0.045 + i * 0.105, side * 0.36), 0.003)
				b.box("wood", Vector3(0.02, 0.085, 0.72), Vector3(side * 0.22, y + 0.045 + i * 0.105, 0), 0.003)
	b.box("wood_edge", Vector3(0.48, 0.025, 0.76), Vector3(0, 0.77, 0), 0.004)
	b.box("accent_teal", Vector3(0.12, 0.17, 0.28), Vector3(0.06, 0.87, -0.18), 0.02)
	b.box("server_dark", Vector3(0.004, 0.11, 0.13), Vector3(-0.002, 0.86, -0.12), 0.0)
	b.cylinder("chrome", 0.018, 0.012, Vector3(0.002, 0.9, -0.26), 0.002, 12, Vector3(0, 0, 90))
	b.cylinder("chrome", 0.004, 0.3, Vector3(0.08, 0.95, -0.3), 0.001, 5, Vector3(24, 0, 0))
	b.box("accent_blue", Vector3(0.18, 0.07, 0.24), Vector3(0.02, 0.82, 0.19), 0.02)
	b.lathe("ceramic", [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.04, 0.09), Vector2(0.034, 0.09), Vector2(0.032, 0.07)],
			Vector3(-0.1, 0.783, 0.01), 12)
	return b.build()


## Bord op een voet, 1,35 m hoog. Tekst komt er als Label3D op.
static func warning_board() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_shade(b, Vector2(0.6, 0.4))
	b.box("plastic_dark", Vector3(0.44, 0.05, 0.32), Vector3(0, 0.025, 0), 0.012)
	b.box("metal_light", Vector3(0.05, 0.7, 0.04), Vector3(0, 0.37, 0), 0.006)
	b.box("server_dark", Vector3(0.82, 0.66, 0.03), Vector3(0, 1.02, 0), 0.01)
	b.box("accent_mustard", Vector3(0.78, 0.62, 0.034), Vector3(0, 1.02, 0), 0.008)
	return b.build()


## Werklampje met knikarm. Nulpunt is het blad, de kap wijst naar voren.
static func work_lamp() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("server_dark", 0.08, 0.025, Vector3.ZERO, 0.006, 16)
	b.tube("metal_light", PackedVector3Array([Vector3(0, 0.02, 0), Vector3(-0.06, 0.3, 0), Vector3(0.05, 0.52, 0.06)]), 0.009, 6)
	b.lathe("accent_mustard", [Vector2(0.1, 0), Vector2(0.075, 0.07), Vector2(0.03, 0.11), Vector2(0, 0.115)],
			Vector3(0.09, 0.45, 0.1), 16, Vector3(-28, 0, -22))
	b.lathe("glow_warm", [Vector2(0, 0.012), Vector2(0.092, 0.01)], Vector3(0.09, 0.45, 0.1), 16, Vector3(-28, 0, -22))
	return b.build()


static func wall_calendar() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("paper", Vector3(0.62, 0.8, 0.02), Vector3.ZERO, 0.003)
	b.box("accent_teal", Vector3(0.62, 0.16, 0.024), Vector3(0, 0.33, 0), 0.003)
	for row in 4:
		for column in 7:
			b.box("paper_manila", Vector3(0.06, 0.05, 0.004), Vector3(-0.24 + column * 0.08, -0.12 - row * 0.066, 0.01), 0.0)
	# De ene dag waarop er niets gebeurde.
	_disc(b, "leaf", 0.032, 0.006, Vector3(0.08, -0.186, 0.01))
	return b.build()


## Kozijn van 1,5 m breed in een hoge muur van 0,25 m dik.
static func workshop_door_frame() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for x: float in [-0.75, 0.75]:
		b.box("metal_green", Vector3(0.07, 2.3, 0.32), Vector3(x, 1.15, 0), 0.012)
	b.box("metal_green", Vector3(1.57, 0.08, 0.32), Vector3(0, 2.3, 0), 0.012)
	b.box("accent_mustard", Vector3(1.46, 0.008, 0.25), Vector3(0, 0.008, 0), 0.0)
	return b.build()


## Eén strook van het gordijn, hangt vanaf het nulpunt naar beneden.
static func curtain_strip() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("curtain_plastic", Vector3(0.17, 2.05, 0.006), Vector3(0, -1.03, 0), 0.0)
	return b.build()
