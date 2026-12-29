extends Control
## Prompt at an object: key, progress ring and what you are about to do.

const RING := 13.0
const PADDING := 7.0
const FONT_SIZE := 15

var _text: String = ""
var _progress: float = 0.0
var _card := StyleBoxFlat.new()


func _ready() -> void:
	_card.bg_color = Stationery.PAPER
	_card.set_corner_radius_all(5)
	_card.shadow_color = Color(0, 0, 0, 0.45)
	_card.shadow_size = 4
	_card.shadow_offset = Vector2(0, 1)


func show_prompt(text: String, progress: float) -> void:
	visible = true
	if text == _text and progress == _progress:
		return
	_text = text
	_progress = progress
	var width := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	size = Vector2(PADDING * 3.0 + RING * 2.0 + width + 4.0, RING * 2.0 + PADDING * 2.0 - 2.0)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_style_box(_card, Rect2(Vector2.ZERO, size))
	var middle := Vector2(PADDING + RING, size.y / 2.0)
	draw_arc(middle, RING - 1.5, 0.0, TAU, 40, Stationery.PAPER_SHADE, 3.0, true)
	if _progress > 0.0:
		draw_arc(middle, RING - 1.5, -PI / 2.0, -PI / 2.0 + TAU * _progress, 40, Stationery.BLUE, 3.0, true)
	var key_width := font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, middle + Vector2(-key_width / 2.0, 5.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Stationery.INK)
	draw_string(font, Vector2(PADDING * 2.0 + RING * 2.0, middle.y + 5.5), _text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Stationery.INK)
