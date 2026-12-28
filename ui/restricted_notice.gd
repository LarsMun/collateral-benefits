class_name RestrictedNotice
extends CanvasLayer
## Rustige regel bovenin beeld zolang de speler in verboden gebied is.
## Hangt onder een RestrictedArea, die hem zelf aanmaakt.

const TEXT := "Verboden gebied"
const TOP := 18.0
const FADE_TIME := 0.25

var _tag := PanelContainer.new()

@onready var _area: RestrictedArea = get_parent()


func _ready() -> void:
	layer = 5 # onder de meldingen en het eindscherm
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.05, 0.06, 0.065, 0.78)
	card.border_color = Color("d9a93b")
	card.border_width_left = 4
	card.set_corner_radius_all(3)
	card.set_content_margin_all(7.0)
	card.content_margin_left = 14.0
	card.content_margin_right = 14.0
	_tag.add_theme_stylebox_override("panel", card)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.modulate.a = 0.0
	_tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tag.offset_top = TOP
	var text := Label.new()
	text.text = TEXT
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", Stationery.PAPER)
	_tag.add_child(text)
	add_child(_tag)
	visible = false


func is_shown() -> bool:
	return _area.trespasser() != null


func _process(delta: float) -> void:
	_tag.modulate.a = move_toward(_tag.modulate.a, 1.0 if is_shown() else 0.0, delta / FADE_TIME)
	visible = _tag.modulate.a > 0.0
