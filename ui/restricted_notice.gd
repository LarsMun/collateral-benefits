class_name RestrictedNotice
extends CanvasLayer
## Quiet line at the top of the screen while the player is in a restricted area.
## One for all restricted areas; OfficeHud creates it.

const TOP := 18.0
const FADE_TIME := 0.25

var _tag := PanelContainer.new()


func _ready() -> void:
	layer = 5 # below the announcements and the end screen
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
	text.text = "HUD_RESTRICTED"
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", Stationery.PAPER)
	_tag.add_child(text)
	add_child(_tag)
	visible = false


func is_shown() -> bool:
	for area: RestrictedArea in get_tree().get_nodes_in_group("restricted_areas"):
		if area.trespasser() != null:
			return true
	return false


func _process(delta: float) -> void:
	_tag.modulate.a = move_toward(_tag.modulate.a, 1.0 if is_shown() else 0.0, delta / FADE_TIME)
	visible = _tag.modulate.a > 0.0
