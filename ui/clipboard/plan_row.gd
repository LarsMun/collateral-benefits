class_name PlanRow
extends MarginContainer
## Eén stap op het plan: zwartgelakt met een hint, of een notitie met een vinkje.

const LEFT := 40
const RIGHT := 34
const TOP := 12
const BAR_HEIGHT := 19.0

var step: PlanStep

var _number: int
var _text := Label.new()


func _init(number: int, new_step: PlanStep) -> void:
	_number = number
	step = new_step
	add_theme_constant_override("margin_left", LEFT)
	add_theme_constant_override("margin_right", RIGHT)
	add_theme_constant_override("margin_top", TOP)
	add_theme_constant_override("margin_bottom", TOP + 6)
	custom_minimum_size.y = 104
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_text)
	if step.is_done:
		_write_note()
	else:
		_write_hint()


func text() -> String:
	return _text.text


## Uit de losse hand: schuin, met blauwe pen.
func _write_note() -> void:
	_text.text = Texts.one(step.note)
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", Stationery.BLUE)
	_text.ready.connect(func() -> void:
		var hand := FontVariation.new()
		hand.base_font = _text.get_theme_default_font()
		hand.variation_transform = Transform2D(Vector2(1.0, 0.03), Vector2(0.26, 1.0), Vector2.ZERO)
		_text.add_theme_font_override("font", hand))


func _write_hint() -> void:
	add_theme_constant_override("margin_top", TOP + int(BAR_HEIGHT) + 10)
	_text.text = Texts.one("CLIPBOARD_PLAN_HINT", {"hint": Texts.one(step.hint)}) if step.is_hinted else ""
	_text.add_theme_font_size_override("font_size", 14)
	_text.add_theme_color_override("font_color", Stationery.PENCIL)


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(8, TOP + 17), "%d." % _number, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Stationery.INK)
	if step.is_done:
		var at := Vector2(size.x - 28, TOP)
		draw_polyline([at + Vector2(0, 12), at + Vector2(7, 20), at + Vector2(23, -3)], Stationery.BLUE, 3.0, true)
	else:
		_draw_bars()
	Stationery.line(self, Vector2(4, size.y - 1), Vector2(size.x - 4, size.y - 1), Stationery.FAINT, 1.0)


## Zwarte stift: twee halen die net niet even lang zijn.
func _draw_bars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _number
	var right := size.x - RIGHT - rng.randf_range(0.0, 50.0)
	var ink := Color("1c1b1a")
	draw_rect(Rect2(LEFT, TOP + 1, right - LEFT, BAR_HEIGHT - 2), ink)
	for i in 4:
		var y := TOP + 2.0 + i * (BAR_HEIGHT - 4.0) / 3.0
		draw_line(Vector2(LEFT - rng.randf_range(0, 5), y), Vector2(right + rng.randf_range(0, 6), y + rng.randf_range(-1, 1)), ink, 4.0, true)
