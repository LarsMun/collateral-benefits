extends Control
## Wat de speler bij zich heeft: een kaartje met per voorwerp een tekeningetje.
## Zit er niets in, dan is het er niet.

const CELL := 46.0
const PADDING := 7.0
const CAPTION := "In bruikleen"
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
	draw_string(get_theme_default_font(), Vector2(0, PADDING + 9.0), CAPTION,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Stationery.PENCIL)
	var left := (size.x - _items.size() * CELL) / 2.0
	for i in _items.size():
		var middle := Vector2(left + (i + 0.5) * CELL, size.y - PADDING - CELL / 2.0)
		if _items[i] == &"wrench":
			_draw_wrench(middle)
		elif _items[i] == &"gas_spring":
			_draw_gas_spring(middle)
		else:
			Stationery.box(self, Rect2(middle - Vector2(12, 10), Vector2(24, 20)))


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
