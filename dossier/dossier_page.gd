class_name DossierPage
extends Control
## Het dossier als velletje papier. Schaalt mee met zijn eigen grootte, zodat het
## op elk formaat hetzelfde oogt. De maten hieronder horen bij 420 x 560.

const BASE_SIZE := Vector2(420, 560)
const PAPER := Color("e9e4d4")
const PAPER_EDGE := Color("b9b19b")
const INK := Color("24262c")
const FORM_INK := Color("5b5f66")
const COFFEE := Color("7a5a35")
const TYPED_SIZE := 14

## Lettergrootte per stijl (theme_type_variation in de scène).
const FONT_SIZES: Dictionary[StringName, int] = {
	&"Heading": 21,
	&"FormLabel": 10,
	&"SectionLabel": 11,
	&"Typed": TYPED_SIZE,
	&"Check": 12,
	&"Small": 10,
	&"StampBig": 19,
	&"StampSmall": 9,
}
## Ruimte tussen onderdelen per stijl.
const SEPARATIONS: Dictionary[StringName, int] = {
	&"PageColumn": 8,
	&"TightColumn": 1,
	&"ClueColumn": 5,
	&"WideRow": 14,
	&"CheckRow": 5,
}

var _unit: float = 0.0
## Kleiner dan 1 als de tekst anders niet op het papier past.
var _shrink: float = 1.0
var _fit_run: int = 0
var _typed_font: Font
var _form_font: Font

@onready var _margin: MarginContainer = $Margin
@onready var _number: Label = %Number
@onready var _name: RichTextLabel = %PersonName
@onready var _title: RichTextLabel = %JobTitle
@onready var _department: Label = %Department
@onready var _reason: Label = %Reason
@onready var _clue_list: VBoxContainer = %Clues
@onready var _outcome: Label = %Outcome
@onready var _wanted_cause: Label = %WantedCause
@onready var _closing: Label = %Closing
@onready var _stamp: PanelContainer = %Stamp
@onready var _stamp_text: Label = %StampText


func _ready() -> void:
	# Op Mac en Windows staan Courier New en Arial; Liberation is even breed.
	_typed_font = _system_font(["Courier New", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	_form_font = _system_font(["Arial", "Liberation Sans", "DejaVu Sans", "sans-serif"])
	_stamp.resized.connect(_center_stamp)
	resized.connect(_fit_text)
	visibility_changed.connect(_fit_text)
	_fit_text()


func show_dossier(dossier: Dossier) -> void:
	if not is_node_ready():
		await ready
	_number.text = dossier.number
	_name.text = _with_bars(Dossier.REDACTED.repeat(8) + " " + Dossier.REDACTED.repeat(11))
	_title.text = _with_bars(dossier.redacted_title)
	_department.text = dossier.department
	_reason.text = dossier.reason
	_outcome.text = dossier.outcome
	_wanted_cause.text = Texts.one("DOSSIER_WANTED_CAUSE", {"cause": dossier.wanted_cause})
	_closing.text = dossier.closing
	_stamp_text.text = dossier.stamp
	for child in _clue_list.get_children():
		_clue_list.remove_child(child)
		child.queue_free()
	for i in dossier.clues.size():
		_clue_list.add_child(_clue_row(i, dossier.clues[i].text))
	_fit_text()


## Het doelwit is dood: de stempel zegt dat het klaar is.
func set_closed(closed: bool) -> void:
	if closed:
		_stamp_text.text = Texts.one("END_STAMP_CLOSED")
		_stamp.modulate = Color(0.62, 0.13, 0.1, 0.85)
	else:
		_stamp.modulate = Color(0.27, 0.2, 0.52, 0.8)


func _clue_row(index: int, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"CheckRow"
	var letter := Label.new()
	letter.theme_type_variation = &"Typed"
	letter.text = "%s." % char("a".unicode_at(0) + index)
	letter.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var body := Label.new()
	body.theme_type_variation = &"Typed"
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(letter)
	row.add_child(body)
	return row


## Zet blokken om in zwarte balken. De letters eronder staan er echt niet.
func _with_bars(text: String) -> String:
	var ink := INK.to_html(false)
	var blocks := RegEx.create_from_string("%s+" % Dossier.REDACTED)
	return blocks.sub(text.replace("[", "[lb]"), "[bgcolor=#%s][color=#%s]$0[/color][/bgcolor]" % [ink, ink], true)


## Zet alles op maat en maakt de letters kleiner tot het past.
func _fit_text() -> void:
	_fit_run += 1
	var run := _fit_run
	_shrink = 1.0
	_rescale()
	for attempt in 6:
		# Labels weten hun hoogte pas als de breedte verwerkt is.
		await get_tree().process_frame
		await get_tree().process_frame
		if run != _fit_run or not is_visible_in_tree():
			return
		var wanted := _margin.get_combined_minimum_size().y
		if wanted <= size.y:
			return
		_shrink *= clampf(size.y / wanted, 0.9, 0.98)
		_rescale()


func _rescale() -> void:
	var unit := maxf(minf(size.x / BASE_SIZE.x, size.y / BASE_SIZE.y) * _shrink, 0.1)
	if is_equal_approx(unit, _unit):
		return
	_unit = unit
	theme = _build_theme()
	queue_redraw()


func _build_theme() -> Theme:
	var result := Theme.new()
	for style: StringName in FONT_SIZES:
		var is_form := style in [&"FormLabel", &"SectionLabel", &"Heading", &"Small", &"StampBig", &"StampSmall"]
		var color := INK if style in [&"Typed", &"Check", &"Heading"] else FORM_INK
		if style in [&"StampBig", &"StampSmall"]:
			color = Color.WHITE # kleur komt van de stempel zelf
		var font := _form_font if is_form else _typed_font
		var font_size := maxi(roundi(FONT_SIZES[style] * _unit), 1)
		result.set_type_variation(style, &"Label")
		result.set_font(&"font", style, font)
		result.set_font_size(&"font_size", style, font_size)
		result.set_color(&"font_color", style, color)
		result.set_constant(&"line_spacing", style, 0)
	result.set_font(&"normal_font", &"RichTextLabel", _typed_font)
	result.set_font_size(&"normal_font_size", &"RichTextLabel", roundi(TYPED_SIZE * _unit))
	result.set_color(&"default_color", &"RichTextLabel", INK)
	# Anders steekt een zwarte balk over de letter ernaast.
	result.set_constant(&"text_highlight_h_padding", &"RichTextLabel", 0)
	result.set_constant(&"text_highlight_v_padding", &"RichTextLabel", 0)

	for style: StringName in SEPARATIONS:
		var base := &"HBoxContainer" if style.ends_with("Row") else &"VBoxContainer"
		result.set_type_variation(style, base)
		result.set_constant(&"separation", style, roundi(SEPARATIONS[style] * _unit))
	_set_margins(result, &"MarginContainer", 26, 30, 26, 16)

	result.set_type_variation(&"Field", &"PanelContainer")
	result.set_stylebox(&"panel", &"Field", _box(Color(1, 1, 1, 0.28), FORM_INK, 1.0, 6.0, 3.0))
	result.set_type_variation(&"CheckBoxSquare", &"PanelContainer")
	result.set_stylebox(&"panel", &"CheckBoxSquare", _box(Color(1, 1, 1, 0.28), INK, 1.2, 2.5, 0.0))
	result.set_type_variation(&"StampPanel", &"PanelContainer")
	result.set_stylebox(&"panel", &"StampPanel", _box(Color.TRANSPARENT, Color.WHITE, 2.4, 10.0, 4.0, 4.0))
	var line := StyleBoxLine.new()
	line.color = INK
	line.thickness = maxi(roundi(1.6 * _unit), 1)
	result.set_stylebox(&"separator", &"HSeparator", line)
	result.set_constant(&"separation", &"HSeparator", roundi(3 * _unit))
	return result


func _set_margins(to: Theme, style: StringName, left: float, top: float, right: float, bottom: float) -> void:
	to.set_constant(&"margin_left", style, roundi(left * _unit))
	to.set_constant(&"margin_top", style, roundi(top * _unit))
	to.set_constant(&"margin_right", style, roundi(right * _unit))
	to.set_constant(&"margin_bottom", style, roundi(bottom * _unit))


func _box(fill: Color, border: Color, width: float, side: float, vertical: float, corner: float = 0.0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(maxi(roundi(width * _unit), 1))
	result.set_corner_radius_all(roundi(corner * _unit))
	result.content_margin_left = side * _unit
	result.content_margin_right = side * _unit
	result.content_margin_top = vertical * _unit
	result.content_margin_bottom = vertical * _unit
	return result


func _system_font(names: PackedStringArray) -> SystemFont:
	var result := SystemFont.new()
	result.font_names = names
	result.font_weight = 700
	return result


func _center_stamp() -> void:
	_stamp.pivot_offset = _stamp.size / 2.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# Kring van een koffiekop, half van het papier af.
	var center := Vector2(size.x - 34.0 * _unit, 22.0 * _unit)
	draw_arc(center, 43.0 * _unit, 0.0, TAU, 96, Color(COFFEE, 0.13), 4.5 * _unit, true)
	draw_arc(center, 41.0 * _unit, 1.2, 4.4, 64, Color(COFFEE, 0.16), 1.6 * _unit, true)
	draw_rect(Rect2(Vector2.ZERO, size), PAPER_EDGE, false, maxf(_unit, 1.0))
