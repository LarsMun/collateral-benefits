class_name FurnitureMeshes
extends RefCounted
## Ontwerp van alle kantoormeubels. bake_meshes.gd slaat het resultaat op in meshes/.
## Voorkant is +Z, behalve bij de stoel: wie erop zit kijkt naar -Z.

const FORM := Rect2(0, 0, 192, 256)
const LIST := Rect2(384, 256, 128, 256)
const CALENDAR := Rect2(192, 0, 128, 160)
const PHOTO := Rect2(320, 0, 192, 144)
const BADGE := Rect2(320, 144, 96, 128)
const NOTICE := Rect2(0, 256, 256, 160)
const DRAWING := Rect2(256, 272, 128, 144)

const DESK_TOP := 0.74
const PANEL_FRONT := -0.367 # z van het scheidingspaneel, gezien vanaf het bureaumidden


## Naam van het meshbestand -> functie die het bouwt.
static func all() -> Dictionary[String, Callable]:
	return {
		"desk_frame": desk_frame,
		"desk_drawers": desk_drawers,
		"desk_partition": desk_partition,
		"chair_base": chair_base,
		"chair_gas_spring": chair_gas_spring,
		"chair_seat": chair_seat,
		"computer_monitor": computer_monitor,
		"computer_screen": computer_screen,
		"computer_keyboard": computer_keyboard,
		"computer_mouse": computer_mouse,
		"computer_cable": computer_cable,
		"clutter_a_loose": clutter_a_loose,
		"clutter_a_pinned": clutter_a_pinned,
		"clutter_b_loose": clutter_b_loose,
		"clutter_b_pinned": clutter_b_pinned,
		"clutter_c_loose": clutter_c_loose,
		"clutter_c_pinned": clutter_c_pinned,
		"plant_pot": plant_pot,
		"plant_leaves": plant_leaves,
		"plant_tendrils": plant_tendrils,
		"cabinet": cabinet,
		"cabinet_drawer": cabinet_drawer,
		"printer_stand": printer_stand,
		"printer": printer,
		"cooler_body": cooler_body,
		"cooler_bottle": cooler_bottle,
		"trash_bin": trash_bin,
		"whiteboard_frame": whiteboard_frame,
		"whiteboard_board": whiteboard_board,
	}


# --- Bureau ---

static func desk_frame() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	# Blad: houten vlak in een donkere rand.
	b.box("wood_edge", Vector3(1.6, 0.036, 0.8), Vector3(0, 0.72, 0), 0.01)
	b.box("wood", Vector3(1.57, 0.012, 0.77), Vector3(0, 0.734, 0), 0.004)
	b.box("fabric_petrol", Vector3(0.78, 0.006, 0.36), Vector3(0.04, 0.741, 0.19), 0.003)
	b.cylinder("plastic_dark", 0.035, 0.005, Vector3(0.36, 0.739, -0.29), 0.002, 12)
	# Poot links en steun rechts achter het ladeblok.
	b.box("metal_light", Vector3(0.07, 0.035, 0.72), Vector3(-0.72, 0.03, 0), 0.01)
	b.box("metal_light", Vector3(0.05, 0.65, 0.16), Vector3(-0.72, 0.36, -0.06), 0.012)
	b.box("metal_light", Vector3(0.05, 0.035, 0.66), Vector3(-0.72, 0.685, 0), 0.008)
	for z: float in [-0.33, 0.33]:
		b.cylinder("plastic_dark", 0.024, 0.014, Vector3(-0.72, 0, z), 0.003, 8)
	b.box("metal_light", Vector3(0.05, 0.7, 0.05), Vector3(0.75, 0.35, -0.34), 0.01)
	# Achterschot, kabelgoot en de kabels die eruit hangen.
	b.box("metal_green", Vector3(1.42, 0.3, 0.018), Vector3(0.01, 0.52, -0.345), 0.005)
	b.box("plastic_dark", Vector3(0.95, 0.012, 0.11), Vector3(-0.14, 0.61, -0.27), 0.003)
	b.box("plastic_dark", Vector3(0.95, 0.06, 0.01), Vector3(-0.14, 0.64, -0.215), 0.003)
	b.box("plastic_key", Vector3(0.3, 0.035, 0.05), Vector3(-0.25, 0.635, -0.28), 0.006)
	b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(-0.45, 0.62, -0.26),
			Vector3(-0.52, 0.5, -0.24), Vector3(-0.56, 0.2, -0.27), Vector3(-0.5, 0.022, -0.22),
			Vector3(-0.4, 0.012, -0.32)]), 0.009, 5)
	b.tube("accent_mustard", FurnitureBuilder.smooth([Vector3(-0.1, 0.62, -0.23),
			Vector3(0.0, 0.5, -0.2), Vector3(0.12, 0.62, -0.23)]), 0.006, 5)
	return b.build()


static func desk_drawers() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.36, 0.05, 0.54), Vector3(0.54, 0.025, -0.01), 0.006)
	b.box("metal_green", Vector3(0.4, 0.65, 0.6), Vector3(0.54, 0.375, 0.0), 0.012)
	var fronts := [[0.62, 0.13, 0.0], [0.455, 0.17, 0.05], [0.215, 0.28, 0.0]]
	for front: Array in fronts:
		var open: float = front[2]
		var z := 0.312 + open
		b.box("metal_green_light", Vector3(0.372, front[1], 0.024), Vector3(0.54, front[0], z), 0.008)
		b.box("plastic_dark", Vector3(0.14, 0.018, 0.02), Vector3(0.54, front[0] + front[1] * 0.5 - 0.04, z + 0.018), 0.006)
		if open > 0.0:
			# De middelste la gaat nooit helemaal dicht: er steekt een dossier uit.
			b.box("plastic_dark", Vector3(0.34, front[1] - 0.04, open), Vector3(0.54, front[0] - 0.01, 0.3 + open * 0.5), 0.0)
			b.box("paper_manila", Vector3(0.2, 0.05, 0.03), Vector3(0.49, front[0] + front[1] * 0.5 - 0.01, 0.322), 0.002, Vector3(0, 0, 7))
	b.cylinder("chrome", 0.01, 0.006, Vector3(0.68, 0.645, 0.324), 0.002, 8, Vector3(90, 0, 0))
	return b.build()


static func desk_partition() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for x: float in [-0.39, 0.39]:
		b.box("fabric_sage", Vector3(0.765, 0.4, 0.026), Vector3(x, 0.975, -0.381), 0.01)
	b.box("metal_light", Vector3(1.6, 0.024, 0.036), Vector3(0, 1.188, -0.381), 0.008)
	b.box("metal_light", Vector3(1.6, 0.024, 0.036), Vector3(0, 0.764, -0.381), 0.006)
	for x: float in [-0.787, 0.787]:
		b.box("metal_light", Vector3(0.026, 0.42, 0.036), Vector3(x, 0.976, -0.381), 0.008)
	return b.build()


# --- Bureaustoel ---

static func chair_base() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("plastic_dark", 0.046, 0.045, Vector3(0, 0.07, 0), 0.01, 14)
	for i in 5:
		b.origin = FurnitureBuilder.pose(Vector3.ZERO, Vector3(0, 72.0 * i + 18.0, 0))
		b.box("metal_light", Vector3(0.05, 0.27, 0.035), Vector3(0, 0.093, 0.165), 0.01,
				Vector3(97, 0, 0), Vector2(0.65, 0.7))
		b.cylinder("chrome", 0.007, 0.035, Vector3(0, 0.05, 0.285), 0.001, 6)
		b.box("plastic_dark", Vector3(0.024, 0.036, 0.05), Vector3(0, 0.048, 0.285), 0.01, Vector3(0, 30.0 * i, 0))
		for x: float in [-0.019, 0.019]:
			var wheel := Vector3(0, 0.029, 0.285) + Vector3(x, 0, 0).rotated(Vector3.UP, deg_to_rad(30.0 * i))
			b.origin = b.origin * FurnitureBuilder.pose(wheel, Vector3(0, 30.0 * i, 90))
			b.cylinder("plastic_dark", 0.029, 0.016, Vector3(0, -0.008, 0), 0.004, 12)
			b.origin = FurnitureBuilder.pose(Vector3.ZERO, Vector3(0, 72.0 * i + 18.0, 0))
	return b.build()


## Nulpunt is de onderkant van de veer, 0,10 m boven de vloer.
static func chair_gas_spring() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("plastic_dark", 0.034, 0.05, Vector3.ZERO, 0.006, 14)
	b.cylinder("accent_mustard", 0.036, 0.018, Vector3(0, 0.02, 0), 0.003, 14)
	b.cylinder("chrome", 0.024, 0.215, Vector3(0, 0.045, 0), 0.003, 14)
	b.cylinder("plastic_dark", 0.034, 0.022, Vector3(0, 0.24, 0), 0.004, 14)
	return b.build()


## Nulpunt is de bovenkant van de gasveer, 0,36 m boven de vloer.
static func chair_seat() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.origin = Transform3D(Basis.IDENTITY, Vector3(0, -0.36, 0))
	b.box("metal_light", Vector3(0.18, 0.035, 0.26), Vector3(0, 0.375, 0.02), 0.01)
	b.box("plastic_dark", Vector3(0.44, 0.025, 0.42), Vector3(0, 0.4, 0.0), 0.012)
	var sag := func(point: Vector3) -> Vector3:
		# Doorgezeten kuil in het midden, voorrand die naar beneden loopt.
		var worn := 0.018 * exp(-(point.x * point.x + point.z * point.z) / 0.018) if point.y > 0.0 else 0.0
		return point - Vector3(0, worn + maxf(0.0, -point.z - 0.12) * 0.22, 0)
	b.cushion("fabric_petrol", Vector3(0.5, 0.085, 0.49), Vector3(0, 0.4425, 0), 0.036, Vector3.ZERO, sag)
	var hollow := func(point: Vector3) -> Vector3:
		point.x *= lerpf(1.0, 0.86, clampf(point.y / 0.5 + 0.5, 0.0, 1.0))
		return point + Vector3(0, 0, -1.1 * point.x * point.x - 0.25 * point.y * point.y)
	b.box("plastic_dark", Vector3(0.07, 0.4, 0.022), Vector3(0, 0.56, 0.285), 0.008, Vector3(8, 0, 0))
	b.box("plastic_dark", Vector3(0.07, 0.022, 0.2), Vector3(0, 0.378, 0.19), 0.008)
	b.cushion("plastic_dark", Vector3(0.45, 0.5, 0.05), Vector3(0, 0.82, 0.3), 0.022, Vector3(8, 0, 0), hollow)
	b.cushion("fabric_petrol", Vector3(0.44, 0.49, 0.07), Vector3(0, 0.82, 0.272), 0.032, Vector3(8, 0, 0), hollow)
	for x: float in [-1.0, 1.0]:
		b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(x * 0.16, 0.39, 0.05),
				Vector3(x * 0.27, 0.4, 0.05), Vector3(x * 0.29, 0.5, 0.05), Vector3(x * 0.29, 0.67, 0.02)], 4), 0.016, 6)
		b.cushion("plastic_dark", Vector3(0.065, 0.032, 0.27), Vector3(x * 0.29, 0.685, 0.0), 0.014)
	b.tube("chrome", PackedVector3Array([Vector3(0.08, 0.375, -0.03), Vector3(0.25, 0.37, -0.05)]), 0.006, 5)
	b.box("plastic_dark", Vector3(0.05, 0.012, 0.03), Vector3(0.265, 0.37, -0.052), 0.004)
	return b.build()


# --- Computer. Nulpunt is het midden van het bureaublad. ---

## Plaatst wat hierna komt op het scherm, dat iets achterover leunt.
static func _tilt_monitor(b: FurnitureBuilder) -> void:
	b.origin = FurnitureBuilder.pose(Vector3(0, 0.275, -0.14), Vector3(-5, 0, 0))


static func computer_monitor() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_beige", Vector3(0.28, 0.022, 0.22), Vector3(0, 0.012, -0.18), 0.009)
	b.cylinder("plastic_dark", 0.05, 0.07, Vector3(0, 0.02, -0.19), 0.006, 12)
	_tilt_monitor(b)
	# Ouderwets dikke kast met een taps toelopende achterkant.
	b.box("plastic_beige", Vector3(0.5, 0.39, 0.075), Vector3.ZERO, 0.016)
	b.box("plastic_beige", Vector3(0.44, 0.11, 0.33), Vector3(0, 0.0, -0.085), 0.014, Vector3(-90, 0, 0), Vector2(0.68, 0.66))
	b.box("plastic_dark", Vector3(0.45, 0.312, 0.01), Vector3(0, 0.022, 0.0355), 0.004)
	for i in 5:
		b.box("plastic_dark", Vector3(0.2, 0.006, 0.006), Vector3(0, 0.152 - i * 0.0085, -0.048 - i * 0.017), 0.0)
	b.box("plastic_dark", Vector3(0.05, 0.012, 0.006), Vector3(-0.19, -0.163, 0.037), 0.002)
	b.box("led_green", Vector3(0.01, 0.01, 0.006), Vector3(0.215, -0.163, 0.038), 0.002)
	b.box("note_yellow", Vector3(0.06, 0.06, 0.002), Vector3(0.21, 0.155, 0.043), 0.0, Vector3(6, 0, -8))
	return b.build()


static func computer_screen() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_tilt_monitor(b)
	b.picture("screen", Vector2(0.428, 0.29), Vector3(0, 0.022, 0.0412))
	return b.build()


static func computer_keyboard() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.origin = FurnitureBuilder.pose(Vector3(0, 0.014, 0.16), Vector3(5, 0, 0))
	b.box("plastic_beige", Vector3(0.45, 0.022, 0.165), Vector3.ZERO, 0.007)
	for row in 4:
		for column in 14:
			if column == 10:
				continue
			var key := "plastic_key"
			if column == 9 or row == 0:
				key = "metal_green"
			if row == 0 and column == 0:
				key = "accent_mustard"
			if row == 3 and column >= 2 and column <= 7:
				if column == 2:
					b.box("plastic_key", Vector3(0.172, 0.01, 0.028), Vector3(-0.0605, 0.014, 0.054), 0.0025)
				continue
			b.box(key, Vector3(0.025, 0.01, 0.028), Vector3(-0.201 + column * 0.0309, 0.014, -0.054 + row * 0.036), 0.0025)
	return b.build()


static func computer_mouse() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cushion("plastic_beige", Vector3(0.06, 0.034, 0.1), Vector3(0.31, 0.02, 0.17), 0.015, Vector3(0, 8, 0))
	b.box("plastic_dark", Vector3(0.008, 0.008, 0.024), Vector3(0.305, 0.036, 0.14), 0.002, Vector3(0, 8, 0))
	b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(0.303, 0.012, 0.12), Vector3(0.32, 0.008, 0.03),
			Vector3(0.28, 0.008, -0.08), Vector3(0.33, 0.008, -0.2), Vector3(0.36, 0.0, -0.29)], 4), 0.004, 4)
	return b.build()


## Los snoer met een gerafeld uiteinde. Later een moordwapen.
static func computer_cable() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.tube("plastic_dark", FurnitureBuilder.smooth([Vector3(0.1, 0.2, -0.27), Vector3(0.18, 0.05, -0.31),
			Vector3(0.28, 0.009, -0.27), Vector3(0.43, 0.009, -0.17), Vector3(0.43, 0.009, -0.03),
			Vector3(0.35, 0.02, -0.05), Vector3(0.38, 0.009, -0.15), Vector3(0.42, 0.012, -0.24)]), 0.0075, 6)
	b.tube("accent_mustard", PackedVector3Array([Vector3(0.42, 0.012, -0.235), Vector3(0.427, 0.02, -0.265)]), 0.009, 6)
	for i in 3:
		b.tube("chrome", PackedVector3Array([Vector3(0.427, 0.02, -0.265),
				Vector3(0.418 + i * 0.012, 0.03 - (i % 2) * 0.01, -0.295)]), 0.002, 4)
	return b.build()


# --- Rommel. Nulpunt is het midden van het bureaublad; het midden blijft vrij. ---

static func _print(b: FurnitureBuilder, size: Vector2, center: Vector3, region: Rect2,
		degrees := Vector3.ZERO) -> void:
	b.picture("prints", size, center, degrees, Rect2(region.position / 512.0, region.size / 512.0))


static func _sheet(b: FurnitureBuilder, center: Vector3, turn: float, region := FORM) -> void:
	b.box("paper", Vector3(0.2, 0.002, 0.28), center, 0.0, Vector3(0, turn, 0))
	_print(b, Vector2(0.2, 0.28), center + Vector3(0, 0.0018, 0), region, Vector3(-90, turn, 0))


static func _mug(b: FurnitureBuilder, base: Vector3, material: String, turn := 0.0, tip := 0.0) -> void:
	var before := b.origin
	b.origin = before * FurnitureBuilder.pose(base, Vector3(0, turn, tip))
	b.lathe(material, [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.041, 0.006), Vector2(0.041, 0.092),
			Vector2(0.036, 0.095), Vector2(0.035, 0.078), Vector2(0.035, 0.077)], Vector3.ZERO, 14)
	if tip == 0.0:
		b.cylinder("coffee", 0.0355, 0.004, Vector3(0, 0.074, 0), 0.001, 12)
	else:
		b.lathe("coffee", [Vector2(0.035, 0.078), Vector2(0.034, 0.01), Vector2(0, 0.01)], Vector3.ZERO, 12)
	b.tube(material, FurnitureBuilder.smooth([Vector3(0.038, 0.078, 0), Vector3(0.07, 0.07, 0),
			Vector3(0.07, 0.03, 0), Vector3(0.038, 0.022, 0)], 3), 0.0065, 5)
	b.origin = before


static func _binder(b: FurnitureBuilder, base: Vector3, material: String, label: int, degrees := Vector3.ZERO,
		thickness := 0.065) -> void:
	var before := b.origin
	b.origin = before * FurnitureBuilder.pose(base, degrees)
	b.box(material, Vector3(thickness, 0.31, 0.26), Vector3(0, 0.155, 0), 0.007)
	b.box("paper", Vector3(thickness - 0.014, 0.28, 0.01), Vector3(0, 0.157, -0.128), 0.0)
	b.box("paper", Vector3(thickness - 0.014, 0.008, 0.22), Vector3(0, 0.308, -0.015), 0.0)
	_print(b, Vector2(thickness - 0.02, 0.1), Vector3(0, 0.2, 0.1312), Rect2(label * 64, 416, 64, 96))
	b.cylinder("plastic_dark", 0.014, 0.003, Vector3(0, 0.07, 0.129), 0.001, 10, Vector3(90, 0, 0))
	b.origin = before


static func _pencil_cup(b: FurnitureBuilder, base: Vector3, material: String, pens: Array) -> void:
	b.lathe(material, [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.038, 0.004), Vector2(0.038, 0.1),
			Vector2(0.034, 0.1), Vector2(0.034, 0.03), Vector2(0, 0.03)], base, 12)
	for i in pens.size():
		var lean := Vector3(cos(i * 2.2), 0, sin(i * 2.2))
		b.tube(pens[i], PackedVector3Array([base + lean * 0.008 + Vector3(0, 0.03, 0),
				base + lean * 0.036 + Vector3(0, 0.155 + 0.012 * (i % 3), 0)]), 0.005, 5)


static func _note(b: FurnitureBuilder, x: float, y: float, turn: float, material := "note_yellow") -> void:
	b.box(material, Vector3(0.075, 0.075, 0.002), Vector3(x, y, PANEL_FRONT + 0.004), 0.0, Vector3(-4, 0, turn))


## Netjes: alles recht, gesorteerd en doods.
static func clutter_a_loose() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 4:
		_binder(b, Vector3(-0.715 + i * 0.07, 0, -0.21), "metal_green" if i < 3 else "accent_blue", i)
	b.box("metal_light", Vector3(0.006, 0.17, 0.12), Vector3(-0.462, 0.085, -0.2), 0.002)
	# Postbakjes: in en uit. Uit is leeg.
	for level in 2:
		var y := 0.012 + level * 0.085
		b.box("plastic_dark", Vector3(0.26, 0.008, 0.33), Vector3(-0.6, y, 0.16), 0.003)
		for x: float in [-0.127, 0.127]:
			b.box("plastic_dark", Vector3(0.006, 0.045, 0.33), Vector3(-0.6 + x, y + 0.02, 0.16), 0.002)
		b.box("plastic_dark", Vector3(0.26, 0.045, 0.006), Vector3(-0.6, y + 0.02, -0.002), 0.002)
	for x: float in [-0.12, 0.12]:
		for z: float in [0.01, 0.31]:
			b.box("plastic_dark", Vector3(0.01, 0.085, 0.01), Vector3(-0.6 + x, 0.055, z), 0.0)
	b.box("paper", Vector3(0.21, 0.04, 0.29), Vector3(-0.6, 0.122, 0.165), 0.002)
	_print(b, Vector2(0.21, 0.29), Vector3(-0.6, 0.1425, 0.165), FORM, Vector3(-90, 0, 0))
	# Rechts: mok op onderzetter, pennen op kleur, nietmachine.
	b.cylinder("wood_edge", 0.055, 0.006, Vector3(0.58, 0, 0.2), 0.002, 14)
	_mug(b, Vector3(0.58, 0.006, 0.2), "ceramic", -40)
	_pencil_cup(b, Vector3(0.7, 0, -0.27), "plastic_dark", ["accent_blue", "accent_blue", "accent_mustard"])
	b.box("plastic_dark", Vector3(0.036, 0.014, 0.15), Vector3(0.7, 0.007, -0.05), 0.004)
	b.box("accent_blue", Vector3(0.034, 0.03, 0.15), Vector3(0.7, 0.036, -0.05), 0.009, Vector3(6, 0, 0))
	b.box("note_yellow", Vector3(0.075, 0.025, 0.075), Vector3(0.58, 0.0125, -0.05), 0.001)
	return b.build()


static func clutter_a_pinned() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 3:
		_note(b, 0.45 + i * 0.1, 0.33, 0)
	_print(b, Vector2(0.15, 0.3), Vector3(-0.35, 0.24, PANEL_FRONT + 0.003), LIST)
	return b.build()


## Chaos: iemand die het al maanden niet meer redt.
static func clutter_b_loose() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	_paper_tower(b, Vector3(-0.6, 0, -0.18), 9, rng)
	_paper_tower(b, Vector3(0.63, 0, -0.2), 5, rng)
	# Omgevallen ordner op losse vellen die over de rand hangen.
	_sheet(b, Vector3(-0.45, 0.004, 0.2), 14)
	_sheet(b, Vector3(-0.66, 0.007, 0.22), -9, LIST)
	_sheet(b, Vector3(-0.55, 0.01, 0.27), 33)
	_binder(b, Vector3(-0.47, 0.046, 0.13), "accent_teal", 1, Vector3(0, 35, 90))
	_sheet(b, Vector3(0.6, 0.004, 0.17), -17)
	_sheet(b, Vector3(0.62, 0.007, 0.24), 8, LIST)
	# Drie mokken, waarvan één het heeft opgegeven.
	_mug(b, Vector3(0.52, 0.01, 0.05), "ceramic", 20)
	_mug(b, Vector3(0.7, 0.01, 0.09), "accent_teal", 200)
	_mug(b, Vector3(0.6, 0.051, 0.27), "accent_mustard", 60, 90)
	b.cylinder("coffee", 0.055, 0.003, Vector3(0.545, 0.009, 0.33), 0.001, 11)
	b.cylinder("coffee", 0.03, 0.003, Vector3(0.485, 0.009, 0.35), 0.001, 9)
	# Kringen van eerdere mokken.
	for ring: Vector3 in [Vector3(-0.38, 0, -0.06), Vector3(0.47, 0, 0.27), Vector3(0.44, 0, 0.32)]:
		b.lathe("coffee", [Vector2(0.036, 0.0), Vector2(0.041, 0.0008), Vector2(0.036, 0.0008)],
				Vector3(ring.x, 0.001, ring.z), 16)
	for point: Vector3 in [Vector3(-0.35, 0.03, -0.25), Vector3(-0.3, 0.028, 0.05), Vector3(-0.72, 0.045, 0.06),
			Vector3(0.47, 0.03, -0.1)]:
		b.crumple("paper", point, rng.randf_range(0.03, 0.042), rng)
	for i in 4:
		var start := Vector3(rng.randf_range(-0.42, -0.34), 0.02, 0.28 + i * 0.022)
		b.tube(["accent_blue", "accent_mustard", "plastic_dark", "accent_blue"][i],
				PackedVector3Array([start, start + Vector3(0.13, -0.012, rng.randf_range(-0.05, 0.05))]), 0.005, 5)
	return b.build()


static func _paper_tower(b: FurnitureBuilder, base: Vector3, layers: int, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	var drift := Vector3.ZERO
	var turn := rng.randf_range(-8, 8)
	for i in layers:
		var height := rng.randf_range(0.018, 0.05)
		turn = rng.randf_range(-14, 14)
		drift += Vector3(rng.randf_range(-0.012, 0.014), 0, rng.randf_range(-0.004, 0.016))
		var center := base + drift + Vector3(0, y + height * 0.5, 0)
		if i % 3 == 1:
			var cover: String = ["paper_manila", "accent_blue", "metal_green"][i / 3 % 3]
			b.box(cover, Vector3(0.235, 0.004, 0.31), center - Vector3(0, height * 0.5 - 0.002, 0), 0.001, Vector3(0, turn, 0))
			b.box("paper", Vector3(0.21, height - 0.008, 0.29), center, 0.0, Vector3(0, turn, 0))
			b.box(cover, Vector3(0.235, 0.004, 0.31), center + Vector3(0, height * 0.5 - 0.002, 0), 0.001, Vector3(0, turn, 0))
		else:
			b.box("paper", Vector3(0.21, height, 0.29), center, 0.002, Vector3(0, turn, 0))
		y += height
	_sheet(b, base + drift + Vector3(0, y + 0.001, 0), turn + 6)


static func clutter_b_pinned() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 11:
		var x := -0.7 + i * 0.14 + rng.randf_range(-0.03, 0.03)
		_note(b, x, rng.randf_range(0.18, 0.4), rng.randf_range(-16, 16),
				["note_yellow", "note_yellow", "accent_teal"][i % 3])
	_print(b, Vector2(0.2, 0.28), Vector3(0.33, 0.26, PANEL_FRONT + 0.0035), FORM, Vector3(0, 0, -5))
	return b.build()


## Persoonlijk: een dapper en vergeefs stukje thuis.
static func clutter_c_loose() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_frame(b, Vector3(-0.62, 0, -0.2), Vector2(0.24, 0.19), 18, PHOTO)
	_frame(b, Vector3(-0.7, 0, 0.03), Vector2(0.12, 0.15), 24, BADGE)
	# Plantje in een mosterdgele pot.
	b.lathe("accent_mustard", [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.055, 0.085), Vector2(0.06, 0.09),
			Vector2(0.06, 0.105), Vector2(0.052, 0.105), Vector2(0.05, 0.09)], Vector3(0.67, 0, -0.22), 14)
	b.cylinder("soil", 0.052, 0.006, Vector3(0.67, 0.088, -0.22), 0.001, 12)
	for i in 9:
		var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var reach := 0.07 + 0.012 * (i % 4)
		var root := Vector3(0.67, 0.09, -0.22)
		b.leaf("leaf_pale" if i % 3 == 0 else "leaf", FurnitureBuilder.smooth([root, root + out * reach * 0.6
				+ Vector3(0, 0.1 + 0.01 * (i % 3), 0), root + out * reach * 1.35 + Vector3(0, 0.08, 0)], 4), 0.052, 0.25)
	# Scheurkalender tot het pensioen.
	b.box("wood", Vector3(0.12, 0.015, 0.08), Vector3(-0.46, 0.0075, -0.01), 0.004, Vector3(0, 28, 0))
	b.box("paper", Vector3(0.11, 0.135, 0.022), Vector3(-0.46, 0.08, -0.015), 0.002, Vector3(-12, 28, 0))
	b.origin = FurnitureBuilder.pose(Vector3(-0.46, 0.08, -0.015), Vector3(-12, 28, 0))
	_print(b, Vector2(0.106, 0.13), Vector3(0, 0, 0.0118), CALENDAR)
	b.origin = Transform3D.IDENTITY
	# Beker voor medewerker van de maand.
	b.box("plastic_dark", Vector3(0.07, 0.035, 0.07), Vector3(0.52, 0.0175, -0.27), 0.006)
	b.lathe("accent_mustard", [Vector2(0.022, 0.035), Vector2(0.008, 0.05), Vector2(0.008, 0.075), Vector2(0.034, 0.1),
			Vector2(0.042, 0.15), Vector2(0.036, 0.15), Vector2(0.0, 0.1)], Vector3(0.52, 0, -0.27), 12)
	for x: float in [-1.0, 1.0]:
		b.tube("accent_mustard", FurnitureBuilder.smooth([Vector3(0.52 + x * 0.038, 0.14, -0.27),
				Vector3(0.52 + x * 0.068, 0.13, -0.27), Vector3(0.52 + x * 0.03, 0.095, -0.27)], 3), 0.005, 5)
	_mug(b, Vector3(0.6, 0, 0.17), "accent_teal", -30)
	# Tissues, voor na het functioneringsgesprek.
	b.box("accent_blue", Vector3(0.13, 0.08, 0.23), Vector3(-0.57, 0.04, 0.25), 0.008, Vector3(0, -12, 0))
	b.box("plastic_dark", Vector3(0.035, 0.002, 0.13), Vector3(-0.57, 0.0805, 0.25), 0.0, Vector3(0, -12, 0))
	b.box("paper", Vector3(0.012, 0.07, 0.1), Vector3(-0.57, 0.11, 0.25), 0.005, Vector3(8, -12, 10), Vector2(4.5, 0.55))
	return b.build()


static func _frame(b: FurnitureBuilder, base: Vector3, size: Vector2, turn: float, region: Rect2) -> void:
	b.origin = FurnitureBuilder.pose(base, Vector3(0, turn, 0)) * FurnitureBuilder.pose(
			Vector3(0, size.y * 0.5, 0), Vector3(-12, 0, 0))
	b.box("wood_edge", Vector3(size.x, size.y, 0.018), Vector3.ZERO, 0.005)
	_print(b, size - Vector2(0.036, 0.036), Vector3(0, 0, 0.0095), region)
	b.box("wood_edge", Vector3(0.04, size.y * 0.85, 0.006), Vector3(0, -0.012, -0.035), 0.002, Vector3(22, 0, 0))
	b.origin = Transform3D.IDENTITY


static func clutter_c_pinned() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	_print(b, Vector2(0.2, 0.225), Vector3(0.4, 0.27, PANEL_FRONT + 0.0035), DRAWING, Vector3(0, 0, 3))
	b.box("accent_mustard", Vector3(0.05, 0.016, 0.002), Vector3(0.4, 0.383, PANEL_FRONT + 0.005), 0.0, Vector3(0, 0, -6))
	_note(b, -0.36, 0.37, 5, "accent_teal")
	# Slinger van een verjaardag die niemand heeft gevierd.
	var points: Array[Vector3] = []
	for i in 9:
		var x := 0.0 + i * 0.09 - 0.72
		points.append(Vector3(x, 0.43 - 0.035 * sin(PI * (i % 4) / 4.0), PANEL_FRONT + 0.006))
	b.tube("plastic_key", PackedVector3Array(points), 0.003, 4)
	for i in 8:
		var middle := (points[i] + points[i + 1]) * 0.5
		b.box(["accent_mustard", "accent_teal", "accent_blue"][i % 3], Vector3(0.012, 0.055, 0.002),
				middle - Vector3(0, 0.028, 0), 0.0, Vector3.ZERO, Vector2(4.5, 1))
	return b.build()


# --- Losse meubels ---

static func plant_pot() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.cylinder("plastic_dark", 0.25, 0.025, Vector3.ZERO, 0.008, 20)
	b.lathe("concrete", [Vector2(0, 0.02), Vector2(0.17, 0.02), Vector2(0.18, 0.03), Vector2(0.235, 0.33),
			Vector2(0.25, 0.335), Vector2(0.255, 0.345), Vector2(0.255, 0.385), Vector2(0.247, 0.393),
			Vector2(0.225, 0.393), Vector2(0.22, 0.385), Vector2(0.215, 0.34)], Vector3.ZERO, 20)
	b.cylinder("soil", 0.222, 0.02, Vector3(0, 0.335, 0), 0.004, 16)
	# Het pasje van de vorige eigenaar.
	b.tube("accent_blue", FurnitureBuilder.smooth([Vector3(-0.02, 0.37, 0.16), Vector3(0.05, 0.41, 0.235),
			Vector3(0.075, 0.36, 0.268), Vector3(0.08, 0.31, 0.262)], 4), 0.006, 4)
	b.box("ceramic", Vector3(0.075, 0.1, 0.004), Vector3(0.082, 0.255, 0.247), 0.001, Vector3(10, 18, 6))
	b.origin = FurnitureBuilder.pose(Vector3(0.082, 0.255, 0.247), Vector3(10, 18, 6))
	_print(b, Vector2(0.071, 0.095), Vector3(0, 0, 0.0028), BADGE)
	return b.build()


static func plant_leaves() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 15:
		var t := i / 14.0
		var angle := i * 2.4 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var height := lerpf(0.55, 1.42, t) + rng.randf_range(-0.03, 0.03)
		var reach := lerpf(0.3, 0.1, t)
		var root := Vector3(out.x * 0.06, 0.34, out.z * 0.06)
		var elbow := out * reach + Vector3(0, height, 0)
		b.tube("leaf", FurnitureBuilder.smooth([root, root.lerp(elbow, 0.5) - out * reach * 0.2, elbow], 4), 0.014, 5, 0.007)
		# Het blad hangt over en kromt aan de punt terug, als een klauw.
		var length := lerpf(0.5, 0.36, t)
		var spine: Array[Vector3] = [elbow, elbow + out * length * 0.4 + Vector3(0, 0.07, 0),
				elbow + out * length * 0.8 - Vector3(0, 0.05, 0), elbow + out * length * 0.86 - Vector3(0, 0.22, 0)]
		var color := "leaf_dusk" if i % 5 == 3 else "leaf"
		b.leaf(color, FurnitureBuilder.smooth(spine, 4), lerpf(0.27, 0.2, t), 0.28, 0.3)
		b.tube("leaf_pale", _raise(FurnitureBuilder.smooth(spine, 3), 0.003), 0.006, 4, 0.002)
	return b.build()


static func _raise(points: PackedVector3Array, height: float) -> PackedVector3Array:
	for i in points.size():
		points[i].y += height
	return points


## Ranken die de pot al hebben verlaten.
static func plant_tendrils() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for i in 3:
		b.origin = FurnitureBuilder.pose(Vector3.ZERO, Vector3(0, [20.0, 75.0, 215.0][i], 0))
		var length: float = [0.74, 0.52, 0.6][i]
		var line := FurnitureBuilder.smooth([Vector3(0, 0.35, 0.08), Vector3(0.02, 0.43, 0.2), Vector3(0.03, 0.34, 0.285),
				Vector3(0.0, 0.1, 0.29), Vector3(0.03, 0.014, 0.36), Vector3(-0.05, 0.014, length * 0.75),
				Vector3(0.03, 0.016, length), Vector3(0.1, 0.03, length - 0.02), Vector3(0.08, 0.06, length - 0.07)], 4)
		b.tube("leaf_dusk", line, 0.017, 5, 0.005)
		for j in range(7, line.size() - 4, 4):
			var side := 1.0 if j % 8 == 3 else -1.0
			var root := line[j]
			b.leaf("leaf", FurnitureBuilder.smooth([root, root + Vector3(side * 0.06, 0.05, 0.02),
					root + Vector3(side * 0.15, 0.02, 0.035)], 3), 0.085, 0.2)
	return b.build()


const CABINET_FRONT := 0.29


static func cabinet() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.44, 0.05, 0.54), Vector3(0, 0.025, -0.01), 0.004)
	b.box("metal_green", Vector3(0.48, 1.27, 0.58), Vector3(0, 0.675, 0), 0.012)
	for i in 4:
		if i != 2:
			_cabinet_front(b, 0.2 + i * 0.312, i)
	b.box("plastic_dark", Vector3(0.43, 0.285, 0.004), Vector3(0, 0.824, CABINET_FRONT + 0.001), 0.0)
	# Wat nergens meer in past ligt erbovenop.
	b.box("cardboard", Vector3(0.36, 0.2, 0.32), Vector3(-0.03, 1.41, -0.08), 0.006, Vector3(0, 7, 0))
	b.box("cardboard", Vector3(0.375, 0.05, 0.335), Vector3(-0.03, 1.495, -0.08), 0.006, Vector3(0, 7, 0))
	b.origin = FurnitureBuilder.pose(Vector3(-0.03, 1.41, -0.08), Vector3(0, 7, 0))
	_print(b, Vector2(0.1, 0.075), Vector3(0, -0.03, 0.161), NOTICE)
	b.origin = Transform3D.IDENTITY
	b.box("paper_manila", Vector3(0.22, 0.02, 0.3), Vector3(-0.02, 1.53, -0.07), 0.003, Vector3(0, -14, 0))
	b.box("paper", Vector3(0.2, 0.012, 0.28), Vector3(-0.02, 1.546, -0.07), 0.002, Vector3(0, -8, 0))
	return b.build()


static func _cabinet_front(b: FurnitureBuilder, y: float, label: int) -> void:
	var z := CABINET_FRONT
	b.box("metal_green_light", Vector3(0.446, 0.296, 0.024), Vector3(0, y, z + 0.008), 0.009)
	b.box("chrome", Vector3(0.15, 0.016, 0.022), Vector3(0, y + 0.03, z + 0.03), 0.006)
	b.box("metal_light", Vector3(0.11, 0.052, 0.006), Vector3(0, y + 0.088, z + 0.021), 0.002)
	b.box("paper", Vector3(0.094, 0.036, 0.004), Vector3(0, y + 0.088, z + 0.0235), 0.0)
	b.box("wood_edge", Vector3(0.02 + 0.015 * label, 0.006, 0.002), Vector3(-0.01, y + 0.09, z + 0.0255), 0.0)


## Open la, los onderdeel zodat hij kan schuiven. Nulpunt is het midden van de dichte voorkant.
static func cabinet_drawer() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.origin = Transform3D(Basis.IDENTITY, Vector3(0, -0.824, 0))
	_cabinet_front(b, 0.824, 2)
	b.origin = Transform3D.IDENTITY
	var middle := CABINET_FRONT - 0.17
	b.box("metal_green", Vector3(0.41, 0.01, 0.34), Vector3(0, -0.12, middle), 0.0)
	for x: float in [-0.2, 0.2]:
		b.box("metal_green", Vector3(0.008, 0.22, 0.34), Vector3(x, -0.02, middle), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		var cover: String = ["paper_manila", "paper_manila", "accent_teal", "paper_manila", "paper"][i % 5]
		b.box(cover, Vector3(0.36, 0.23, 0.014), Vector3(rng.randf_range(-0.01, 0.01), 0.0 + rng.randf_range(0, 0.03),
				CABINET_FRONT - 0.03 - i * 0.033), 0.002, Vector3(rng.randf_range(-7, 3), 0, rng.randf_range(-2, 2)))
	return b.build()


static func printer_stand() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("wood", Vector3(0.6, 0.03, 0.5), Vector3(0, 0.555, 0), 0.008)
	b.box("wood_edge", Vector3(0.56, 0.025, 0.46), Vector3(0, 0.12, 0), 0.006)
	for x: float in [-0.265, 0.265]:
		b.box("metal_light", Vector3(0.03, 0.46, 0.44), Vector3(x, 0.32, 0), 0.008)
		for z: float in [-0.18, 0.18]:
			b.cylinder("plastic_dark", 0.035, 0.028, Vector3(x - 0.014, 0.035, z), 0.006, 12, Vector3(0, 0, -90))
			b.box("chrome", Vector3(0.012, 0.05, 0.03), Vector3(x, 0.085, z), 0.002)
	# Papiervoorraad.
	b.box("paper", Vector3(0.21, 0.11, 0.3), Vector3(-0.12, 0.188, 0.04), 0.003, Vector3(0, 6, 0))
	b.box("accent_blue", Vector3(0.214, 0.05, 0.304), Vector3(0.12, 0.158, 0.02), 0.003, Vector3(0, -5, 0))
	b.box("accent_blue", Vector3(0.214, 0.05, 0.304), Vector3(0.12, 0.209, 0.03), 0.003, Vector3(0, 9, 0))
	return b.build()


## Nulpunt is de onderkant van de printer, zodat hij ook op een bureau kan.
static func printer() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.46, 0.09, 0.4), Vector3(0, 0.045, 0), 0.008)
	b.box("plastic_beige", Vector3(0.48, 0.17, 0.42), Vector3(0, 0.165, -0.005), 0.018)
	b.box("plastic_dark", Vector3(0.36, 0.065, 0.01), Vector3(0, 0.17, 0.203), 0.003)
	b.box("plastic_beige", Vector3(0.44, 0.03, 0.3), Vector3(0, 0.262, -0.05), 0.012)
	# Papierlade onder, uitvoer met een vel dat halverwege is blijven steken.
	b.box("plastic_beige", Vector3(0.38, 0.055, 0.016), Vector3(0, 0.045, 0.204), 0.006)
	b.box("plastic_dark", Vector3(0.28, 0.012, 0.13), Vector3(0, 0.145, 0.25), 0.004, Vector3(-8, 0, 0))
	b.box("paper", Vector3(0.2, 0.014, 0.12), Vector3(-0.01, 0.16, 0.25), 0.002, Vector3(-8, 4, 0))
	b.leaf("paper", FurnitureBuilder.smooth([Vector3(0.03, 0.185, 0.19), Vector3(0.03, 0.2, 0.26), Vector3(0.05, 0.25, 0.28),
			Vector3(0.03, 0.29, 0.25)], 3), 0.2, 0.1, 0.25)
	# Achterop: invoer. Voorop: bedieningspaneel met oranje lampje.
	b.box("plastic_dark", Vector3(0.28, 0.17, 0.012), Vector3(0, 0.31, -0.215), 0.005, Vector3(-18, 0, 0))
	b.box("paper", Vector3(0.21, 0.19, 0.012), Vector3(0, 0.33, -0.203), 0.001, Vector3(-18, 0, 0))
	b.box("plastic_dark", Vector3(0.4, 0.014, 0.075), Vector3(0, 0.254, 0.155), 0.005, Vector3(14, 0, 0))
	b.box("accent_teal", Vector3(0.1, 0.006, 0.04), Vector3(-0.1, 0.263, 0.155), 0.002, Vector3(14, 0, 0))
	for i in 3:
		b.box("plastic_key", Vector3(0.022, 0.008, 0.022), Vector3(0.0 + i * 0.034, 0.263, 0.155), 0.003, Vector3(14, 0, 0))
	b.box("led_amber", Vector3(0.028, 0.01, 0.028), Vector3(0.15, 0.263, 0.155), 0.003, Vector3(14, 0, 0))
	return b.build()


static func cooler_body() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("plastic_dark", Vector3(0.32, 0.05, 0.32), Vector3(0, 0.025, 0), 0.006)
	b.box("plastic_beige", Vector3(0.36, 0.94, 0.36), Vector3(0, 0.51, 0), 0.022)
	b.box("metal_green", Vector3(0.29, 0.4, 0.01), Vector3(0, 0.29, 0.179), 0.004)
	# Tapnis met lekbak en twee kraantjes: koud en minder koud.
	b.box("plastic_dark", Vector3(0.28, 0.24, 0.012), Vector3(0, 0.76, 0.178), 0.004)
	b.box("plastic_dark", Vector3(0.27, 0.025, 0.11), Vector3(0, 0.63, 0.225), 0.006)
	b.box("metal_light", Vector3(0.23, 0.006, 0.08), Vector3(0, 0.644, 0.228), 0.002)
	for x: float in [-0.065, 0.065]:
		b.box("plastic_key", Vector3(0.04, 0.045, 0.06), Vector3(x, 0.8, 0.21), 0.008)
		b.cylinder("plastic_key", 0.012, 0.03, Vector3(x, 0.755, 0.225), 0.002, 8)
		b.box("accent_blue" if x < 0.0 else "accent_mustard", Vector3(0.034, 0.014, 0.045), Vector3(x, 0.828, 0.225), 0.004, Vector3(15, 0, 0))
	b.lathe("plastic_beige", [Vector2(0.15, 0.97), Vector2(0.14, 1.0), Vector2(0.1, 1.01), Vector2(0.07, 1.005)], Vector3.ZERO, 18)
	# Bekerhouder aan de zijkant.
	b.box("plastic_dark", Vector3(0.02, 0.04, 0.05), Vector3(0.188, 0.76, 0.02), 0.004)
	b.lathe("metal_light", [Vector2(0.034, 0.6), Vector2(0.044, 0.6), Vector2(0.044, 0.84), Vector2(0.04, 0.84)], Vector3(0.235, 0, 0.02), 12)
	for i in 4:
		b.lathe("paper", [Vector2(0.026, 0.55), Vector2(0.034, 0.6 + 0.012 * i)], Vector3(0.235, 0.012 * i, 0.02), 12)
	b.cylinder("paper", 0.034, 0.02, Vector3(0.235, 0.84, 0.02), 0.003, 12)
	_print(b, Vector2(0.21, 0.131), Vector3(0, 0.36, 0.1855), NOTICE, Vector3(0, 0, -3))
	return b.build()


static func cooler_bottle() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.lathe("water", [Vector2(0.045, 1.0), Vector2(0.05, 1.05), Vector2(0.13, 1.1), Vector2(0.142, 1.12), Vector2(0.142, 1.2),
			Vector2(0.134, 1.21), Vector2(0.134, 1.225), Vector2(0.142, 1.235), Vector2(0.142, 1.32), Vector2(0.134, 1.33),
			Vector2(0.134, 1.345), Vector2(0.142, 1.355), Vector2(0.142, 1.42), Vector2(0.125, 1.44), Vector2(0, 1.44)], Vector3.ZERO, 18)
	# Waterspiegel, bijna op.
	b.cylinder("water", 0.128, 0.004, Vector3(0, 1.16, 0), 0.001, 18)
	b.lathe("water", [Vector2(0.045, 1.05), Vector2(0.12, 1.1), Vector2(0.13, 1.12), Vector2(0.13, 1.16)], Vector3.ZERO, 18)
	return b.build()


static func trash_bin() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	b.lathe("metal_green", [Vector2(0, 0), Vector2(0.105, 0), Vector2(0.11, 0.006), Vector2(0.142, 0.3), Vector2(0.15, 0.302),
			Vector2(0.152, 0.312), Vector2(0.148, 0.32), Vector2(0.137, 0.318), Vector2(0.135, 0.3), Vector2(0.115, 0.02),
			Vector2(0, 0.02)], Vector3.ZERO, 18)
	b.lathe("plastic_dark", [Vector2(0.116, 0.05), Vector2(0.119, 0.052), Vector2(0.1215, 0.075), Vector2(0.119, 0.077)], Vector3.ZERO, 18)
	b.cylinder("plastic_dark", 0.128, 0.01, Vector3(0, 0.2, 0), 0.002, 14)
	for i in 8:
		var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.08 if i < 5 else 0.035)
		b.crumple("paper" if i % 4 else "note_yellow", out + Vector3(0, 0.25 if i < 5 else 0.31, 0), 0.05, rng)
	# Een plan en een ordner die het niet hebben gehaald.
	b.box("paper_manila", Vector3(0.16, 0.24, 0.008), Vector3(0.03, 0.33, -0.05), 0.002, Vector3(-14, 25, 12))
	b.crumple("paper", Vector3(0.2, 0.036, 0.13), 0.04, rng)
	return b.build()


static func whiteboard_frame() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	for x: float in [-0.76, 0.76]:
		b.box("metal_light", Vector3(0.04, 1.72, 0.04), Vector3(x, 0.95, 0), 0.01)
		b.box("metal_light", Vector3(0.045, 0.04, 0.56), Vector3(x, 0.1, 0), 0.01)
		for z: float in [-0.25, 0.25]:
			b.box("plastic_dark", Vector3(0.022, 0.05, 0.04), Vector3(x, 0.065, z), 0.008)
			b.cylinder("plastic_dark", 0.034, 0.024, Vector3(x - 0.012, 0.034, z), 0.006, 12, Vector3(0, 0, -90))
		b.cylinder("plastic_dark", 0.03, 0.05, Vector3(x + signf(x) * 0.018, 1.3, 0), 0.006, 10, Vector3(0, 0, -90.0 * signf(x)))
	b.box("metal_light", Vector3(1.5, 0.035, 0.03), Vector3(0, 0.3, 0), 0.008)
	return b.build()


static func whiteboard_board() -> ArrayMesh:
	var b := FurnitureBuilder.new()
	b.box("metal_green", Vector3(1.46, 0.93, 0.02), Vector3(0, 1.3, -0.002), 0.004)
	for y: float in [0.835, 1.765]:
		b.box("metal_light", Vector3(1.48, 0.035, 0.036), Vector3(0, y, 0), 0.008)
	for x: float in [-0.7225, 0.7225]:
		b.box("metal_light", Vector3(0.035, 0.93, 0.036), Vector3(x, 1.3, 0), 0.008)
	b.picture("whiteboard", Vector2(1.415, 0.9), Vector3(0, 1.3, 0.0092))
	# Afleggoot met stiften en wisser.
	b.box("metal_light", Vector3(0.9, 0.012, 0.075), Vector3(0, 0.83, 0.05), 0.004)
	b.box("metal_light", Vector3(0.9, 0.022, 0.008), Vector3(0, 0.838, 0.086), 0.002)
	b.box("plastic_dark", Vector3(0.13, 0.035, 0.05), Vector3(0.27, 0.853, 0.05), 0.006)
	b.box("fabric_sage", Vector3(0.13, 0.012, 0.05), Vector3(0.27, 0.842, 0.05), 0.002)
	for i in 3:
		b.cylinder(["accent_blue", "plastic_dark", "accent_teal"][i], 0.011, 0.12, Vector3(-0.15 - i * 0.14, 0.848, 0.05), 0.003, 8, Vector3(0, i * 7.0, 90))
	_print(b, Vector2(0.12, 0.16), Vector3(0.628, 0.945, 0.0115), FORM, Vector3(0, 0, -4))
	b.cylinder("accent_mustard", 0.014, 0.01, Vector3(0.628, 1.012, 0.011), 0.003, 10, Vector3(90, 0, 0))
	return b.build()
