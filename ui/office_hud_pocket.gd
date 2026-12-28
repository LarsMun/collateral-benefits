extends Control
## Wat de speler bij zich heeft: een kaartje met per voorwerp een tekeningetje.
## Zit er niets in, dan is het er niet.

const CELL := 46.0
const PADDING := 7.0
const FONT_SIZE := 11

var _items: Array[StringName] = []
var _card := StyleBoxFlat.new()


func _ready() -> void:
	_card.bg_color = Stationery.PAPER
	_card.set_corner_radius_all(4)
	_card.shadow_color = Color(0, 0, 0, 0.45)
	_card.shadow_size = 4
	_card.shadow_offset = Vector2(0, 1)


func show_items(items: Array[StringName]) -> void:
	if items == _items:
		return
	_items = items.duplicate()
	visible = not _items.is_empty()
	size = Vector2(maxf(_items.size() * CELL, 66.0) + PADDING * 2.0, CELL + PADDING * 2.0 + 12.0)
	queue_redraw()


func _draw() -> void:
	draw_style_box(_card, Rect2(Vector2.ZERO, size))
	draw_string(get_theme_default_font(), Vector2(0, PADDING + 9.0), Texts.one("HUD_ON_LOAN"),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Stationery.PENCIL)
	var left := (size.x - _items.size() * CELL) / 2.0
	for i in _items.size():
		var middle := Vector2(left + (i + 0.5) * CELL, size.y - PADDING - CELL / 2.0)
		if _items[i] == &"wrench":
			_draw_wrench(middle)
		elif _items[i] == &"gas_spring":
			_draw_gas_spring(middle)
		elif _items[i] == &"panel_key":
			_draw_key(middle)
		elif _items[i] in [&"descaler", &"rat_poison"]:
			_draw_bottle(middle, Color("5f9aa6") if _items[i] == &"descaler" else Color("8c9a45"), _items[i] == &"rat_poison")
		elif _items[i] in [&"suds_bucket", &"coffee_cup"]:
			_draw_vessel(middle, _items[i] == &"suds_bucket")
		else:
			Stationery.box(self, Rect2(middle - Vector2(12, 10), Vector2(24, 20)))


func _draw_key(middle: Vector2) -> void:
	draw_set_transform(middle, -PI / 4.0)
	for layer: Array in [[Stationery.INK, 1.5], [Color("c0933a"), 0.0]]:
		var edge: float = layer[1]
		draw_circle(Vector2(-10, 0), 7.0 + edge, layer[0], true, -1.0, true)
		draw_rect(Rect2(-5, -2.2, 22, 4.4).grow(edge), layer[0])
		for x: float in [9.0, 14.0]:
			draw_rect(Rect2(x, 1.0, 3.0, 6.0).grow(edge), layer[0])
	draw_circle(Vector2(-11, 0), 2.6, Stationery.PAPER, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## Fles met etiket; bij gif een doodshoofdje.
func _draw_bottle(middle: Vector2, color: Color, is_poison: bool) -> void:
	for layer: Array in [[Stationery.INK, 1.5], [color, 0.0]]:
		draw_rect(Rect2(middle + Vector2(-9, -8), Vector2(18, 25)).grow(layer[1]), layer[0])
		draw_rect(Rect2(middle + Vector2(-4, -18), Vector2(8, 10)).grow(layer[1]), layer[0])
	draw_rect(Rect2(middle + Vector2(-7, -2), Vector2(14, 14)), Stationery.PAPER)
	if not is_poison:
		draw_line(middle + Vector2(-4, 3), middle + Vector2(4, 3), Stationery.INK, 1.4)
		draw_line(middle + Vector2(-4, 7), middle + Vector2(3, 7), Stationery.INK, 1.4)
		return
	draw_circle(middle + Vector2(0, 4), 4.4, Stationery.INK, true, -1.0, true)
	draw_rect(Rect2(middle + Vector2(-2.4, 6), Vector2(4.8, 4.2)), Stationery.INK)
	for x: float in [-1.7, 1.7]:
		draw_circle(middle + Vector2(x, 4), 1.1, Stationery.PAPER, true, -1.0, true)


## Emmer met schuim, of een kopje.
func _draw_vessel(middle: Vector2, is_bucket: bool) -> void:
	var top := 13.0 if is_bucket else 10.0
	var low := 9.0 if is_bucket else 8.0
	var shape: PackedVector2Array = [middle + Vector2(-top, -6), middle + Vector2(top, -6), middle + Vector2(low, 15), middle + Vector2(-low, 15)]
	if is_bucket:
		draw_arc(middle + Vector2(0, -6), 13.0, PI, TAU, 20, Stationery.INK, 1.6, true)
		for x: float in [-7.0, 0.0, 7.0]:
			draw_circle(middle + Vector2(x, -7), 5.0, Color("dfe9ea"), true, -1.0, true)
	else:
		draw_arc(middle + Vector2(11, 3), 5.0, -PI / 2.0, PI / 2.0, 12, Stationery.INK, 2.4, true)
	draw_colored_polygon(shape, Color("4a7f9c") if is_bucket else Color("e4dfd0"))
	shape.append(shape[0])
	draw_polyline(shape, Stationery.INK, 1.5, true)


## Steeksleutel, schuin, met twee open bekken.
func _draw_wrench(middle: Vector2) -> void:
	draw_set_transform(middle, -PI / 4.0)
	var steel := Color("8d9796")
	for layer: Array in [[Stationery.INK, 1.5], [steel, 0.0]]:
		var color: Color = layer[0]
		var edge: float = layer[1]
		draw_rect(Rect2(-13, -3.0 - edge, 26, 6.0 + edge * 2.0), color, true, -1.0, true)
		for side: float in [-1.0, 1.0]:
			var points: PackedVector2Array = []
			var radius := (8.0 if side > 0.0 else 6.8) + edge
			# Rond met een hap eruit aan de buitenkant.
			var gap := 0.55 - edge * 0.06
			for step in 21:
				points.append(Vector2.from_angle(lerpf(gap, TAU - gap, step / 20.0)) * radius)
			points.append(Vector2(-0.5 + edge, -3.2 + edge))
			points.append(Vector2(-0.5 + edge, 3.2 - edge))
			for index in points.size():
				points[index] = Vector2(side * (points[index].x + 14.0), points[index].y)
			draw_colored_polygon(points, color)
	draw_set_transform(Vector2.ZERO)


## Gasveer van een bureaustoel, schuin, met waarschuwingssticker.
func _draw_gas_spring(middle: Vector2) -> void:
	draw_set_transform(middle, PI / 4.0)
	var parts: Array[Array] = [
		[Rect2(-2.6, -20, 5.2, 16), Color("aeb7b5")], # stang
		[Rect2(-4.5, -21, 9, 4), Color("5b605f")],
		[Rect2(-6, -6, 12, 24), Color("5b605f")], # huis
		[Rect2(-7, 13, 14, 6), Color("c0933a")],
	]
	for part in parts:
		draw_rect((part[0] as Rect2).grow(1.5), Stationery.INK, true, -1.0, true)
	for part in parts:
		draw_rect(part[0], part[1], true, -1.0, true)
	draw_colored_polygon([Vector2(0, -4.5), Vector2(5.5, 6), Vector2(-5.5, 6)], Color("e8c04a"))
	draw_line(Vector2(0, -1), Vector2(0, 2.6), Stationery.INK, 1.6, true)
	draw_circle(Vector2(0, 4.6), 0.9, Stationery.INK, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
