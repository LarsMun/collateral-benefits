extends Control
## Klein rond tekentje op een lichaam: zoeken, slepen of potlood.

const RADIUS := 12.0

var _icon: StringName = &""


func show_icon(icon: StringName) -> void:
	if icon != _icon:
		_icon = icon
		queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	draw_circle(middle + Vector2(0, 1.5), RADIUS + 1.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_circle(middle, RADIUS, Color(Stationery.PAPER, 0.92), true, -1.0, true)
	draw_set_transform(middle)
	match _icon:
		&"frisk": # vergrootglas
			draw_arc(Vector2(-1.5, -1.5), 4.2, 0, TAU, 20, Stationery.INK, 1.8, true)
			draw_line(Vector2(1.8, 1.8), Vector2(6, 6), Stationery.INK, 2.6, true)
		&"drag": # pijl met een sleepspoor
			draw_line(Vector2(-6, 0), Vector2(3, 0), Stationery.INK, 2.0, true)
			draw_polyline([Vector2(0, -4.5), Vector2(5.5, 0), Vector2(0, 4.5)], Stationery.INK, 2.0, true)
		&"pencil":
			draw_line(Vector2(5.5, -5.5), Vector2(-2.5, 2.5), Stationery.INK, 4.0, true)
			draw_colored_polygon([Vector2(-4.2, 1.2), Vector2(-1.2, 4.2), Vector2(-6.5, 6.5)], Stationery.INK)
