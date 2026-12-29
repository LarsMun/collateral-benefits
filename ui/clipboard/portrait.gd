class_name Portrait
extends Control
## Sketch of someone in his own colours, to find him again quickly.

## Hairstyles from CharacterParts that look different from plain short.
const LONG_HAIR: Array[StringName] = [&"bob", &"long", &"tucked"]
const BUN: Array[StringName] = [&"updo", &"tied"]
const SHAVED: Array[StringName] = [&"buzz", &"crop"]

## Drawn faintly: this person is ruled out.
var is_faded: bool = false
var appearance: Appearance:
	set(value):
		appearance = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(46, 52)


func _draw() -> void:
	if appearance == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("f3eee0"))
	var middle := size.x / 2.0
	var head := Vector2(middle, 20)
	var hair := appearance.hair_color
	if appearance.head in LONG_HAIR:
		_ellipse(head + Vector2(0, 3), Vector2(12, 14), hair)
	elif appearance.head in BUN:
		_ellipse(head + Vector2(0, -13), Vector2(4.5, 3.5), hair)
	var half := 17.0 * appearance.build_factor
	draw_colored_polygon([Vector2(middle - half, size.y), Vector2(middle - half + 3, 39),
			Vector2(middle - 6, 34), Vector2(middle + 6, 34), Vector2(middle + half - 3, 39),
			Vector2(middle + half, size.y)], appearance.top_color)
	draw_rect(Rect2(middle - 4, 27, 8, 9), appearance.skin_color.darkened(0.15))
	if appearance.wears_tie():
		draw_colored_polygon([Vector2(middle - 7, 34), Vector2(middle + 7, 34), Vector2(middle, 50)],
				appearance.shirt_color)
		draw_colored_polygon([Vector2(middle - 2, 36), Vector2(middle + 2, 36),
				Vector2(middle + 3, 47), Vector2(middle, 51), Vector2(middle - 3, 47)], appearance.tie_color)
	if not appearance.is_bald():
		var volume := Vector2(9.4, 10.0) if appearance.head in SHAVED else Vector2(10.5, 11.0)
		_ellipse(head + Vector2(0, -3), volume, hair)
	_ellipse(head + Vector2(0, 1), Vector2(8.8, 10), appearance.skin_color)
	if not appearance.is_bald():
		_ellipse(head + Vector2(0, -7.5), Vector2(8.6, 4), hair)
	if appearance.has_beard():
		_ellipse(head + Vector2(0, 8), Vector2(6.5, 4.5), hair)
	elif appearance.has_moustache:
		_ellipse(head + Vector2(0, 5.5), Vector2(4.5, 1.6), hair)
	for side: float in [-3.6, 3.6]:
		draw_circle(head + Vector2(side, 0.5), 1.0, Stationery.INK, true, -1.0, true)
		if appearance.has_glasses:
			draw_arc(head + Vector2(side, 0.5), 2.9, 0.0, TAU, 16, Stationery.INK, 0.9, true)
	if appearance.has_guard_gear:
		draw_rect(Rect2(middle - 10, 7, 20, 5), Color("242f42"))
		draw_rect(Rect2(middle - 12, 11, 24, 2), Color("1c1c1d"))
	if appearance.has_headset:
		draw_arc(head, 11.0, PI, TAU, 20, Stationery.INK, 1.4, true)
	if is_faded:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Stationery.PAPER, 0.62))
	Stationery.box(self, Rect2(Vector2.ONE, size - Vector2(2, 2)), Stationery.PENCIL, 1.2)


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points: PackedVector2Array = []
	for i in 24:
		points.append(center + Vector2.from_angle(TAU * i / 24.0) * radius)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 0.8, true)
