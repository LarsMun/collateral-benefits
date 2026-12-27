extends Control
## Tekstballon die boven iemands hoofd blijft hangen.

const MAX_WIDTH := 230.0
const PADDING := Vector2(11, 7)
const FONT_SIZE := 15
const TAIL := 8.0
const FADE := 0.2

var speaker: Node3D
var time_left: float

var _text: String
var _card := StyleBoxFlat.new()


func _init(new_speaker: Node3D, text: String, seconds: float) -> void:
	speaker = new_speaker
	time_left = seconds
	_text = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_card.bg_color = Color("f1ecdf")
	_card.set_corner_radius_all(9)
	_card.shadow_color = Color(0, 0, 0, 0.4)
	_card.shadow_size = 4


func _ready() -> void:
	size = get_theme_default_font().get_multiline_string_size(
			_text, HORIZONTAL_ALIGNMENT_CENTER, MAX_WIDTH, FONT_SIZE) + PADDING * 2.0


func _process(delta: float) -> void:
	time_left -= delta
	modulate.a = move_toward(modulate.a, 1.0 if time_left > 0.0 else 0.0, delta / FADE)
	if time_left <= -FADE or not is_instance_valid(speaker):
		queue_free()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_style_box(_card, Rect2(Vector2.ZERO, size))
	var middle := size.x / 2.0
	draw_colored_polygon([Vector2(middle - 7, size.y - 1), Vector2(middle + 7, size.y - 1),
			Vector2(middle - 2, size.y + TAIL)], _card.bg_color)
	draw_multiline_string(font, PADDING + Vector2(0, font.get_ascent(FONT_SIZE)), _text,
			HORIZONTAL_ALIGNMENT_CENTER, size.x - PADDING.x * 2.0, FONT_SIZE, -1, Stationery.INK)
