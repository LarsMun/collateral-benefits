extends Control
## Tekent het klembord zelf: plank, vellen en metalen klem.

const PAPER_RECT := Rect2(20, 62, 420, 546)

var _box := StyleBoxFlat.new()


func _ready() -> void:
	_box.anti_aliasing_size = 0.6


func _draw() -> void:
	_draw_plank()
	# Een paar vellen eronder, niet helemaal recht.
	_draw_sheet(-0.012, Vector2(-1, 4), Stationery.PAPER_SHADE.darkened(0.12))
	_draw_sheet(0.008, Vector2(2, 2), Stationery.PAPER_SHADE)
	_draw_sheet(0.0, Vector2.ZERO, Stationery.PAPER)
	_draw_clip()


func _fill(rect: Rect2, color: Color, radius: int, shadow: int = 0) -> void:
	_box.bg_color = color
	_box.set_corner_radius_all(radius)
	_box.shadow_size = shadow
	_box.shadow_color = Color(0, 0, 0, 0.4)
	_box.shadow_offset = Vector2(0, shadow * 0.3)
	draw_style_box(_box, rect)


func _draw_plank() -> void:
	_fill(Rect2(Vector2.ZERO, size), Color("3f2b1b"), 14, 14)
	_fill(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 5)), Color("6d4b2e"), 13)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 46:
		var y := rng.randf_range(10.0, size.y - 12.0)
		var x := rng.randf_range(6.0, size.x * 0.6)
		var length := rng.randf_range(60.0, 240.0)
		var color := Color("533720") if i % 3 else Color("7f5a39")
		color.a = rng.randf_range(0.25, 0.6)
		Stationery.line(self, Vector2(x, y), Vector2(minf(x + length, size.x - 6.0), y), color, rng.randf_range(0.8, 1.8))


func _draw_sheet(angle: float, offset: Vector2, color: Color) -> void:
	draw_set_transform(PAPER_RECT.get_center() + offset, angle)
	_fill(Rect2(-PAPER_RECT.size / 2.0, PAPER_RECT.size), color, 2, 4)
	draw_set_transform(Vector2.ZERO)


func _draw_clip() -> void:
	var middle := size.x / 2.0
	_fill(Rect2(middle - 34, -17, 68, 34), Color("6f7576"), 12, 5)
	_fill(Rect2(middle - 32, -16, 64, 30), Color("a9b0b0"), 11)
	draw_circle(Vector2(middle, -5), 5.5, Color("4a4f50"), true, -1.0, true)
	draw_circle(Vector2(middle, -4.3), 4.2, Color("5b3d25"), true, -1.0, true)
	_fill(Rect2(middle - 92, 3, 184, 30), Color("5c6263"), 5, 7)
	_fill(Rect2(middle - 91, 3, 182, 25), Color("9da4a4"), 5)
	_fill(Rect2(middle - 89, 4.5, 178, 7), Color("c9cfce"), 4)
	_fill(Rect2(middle - 91, 21, 182, 3), Color("848b8c"), 1)
	for side: float in [-76.0, 76.0]:
		draw_circle(Vector2(middle + side, 16), 4.0, Color("6a7071"), true, -1.0, true)
		draw_circle(Vector2(middle + side - 0.7, 15.3), 2.8, Color("bcc3c2"), true, -1.0, true)
