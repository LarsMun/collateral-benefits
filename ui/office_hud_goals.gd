extends Control
## Rechtsboven: hoeveel doelwitten er nog zijn, wie de speler gezien heeft en wat
## de extra slachtoffers waard zijn. Schuift opzij voor het klembord.

const WIDTH := 212.0
const LINE := 19.0
const FONT_SIZE := 13
const WARNING := Color("9c2f22")

var _round: OfficeRound
var _lines: Array[Array] = []
var _card := StyleBoxFlat.new()


func _ready() -> void:
	_card.bg_color = Stationery.PAPER
	_card.set_corner_radius_all(4)
	_card.shadow_color = Color(0, 0, 0, 0.45)
	_card.shadow_size = 4
	_card.shadow_offset = Vector2(0, 1)


## `free_width` is het deel van het beeld dat niet onder het klembord ligt.
func follow(office_round: OfficeRound, free_width: float) -> void:
	_round = office_round
	visible = _round != null and not _round.is_over and not _round.assignment.targets.is_empty()
	if not visible:
		return
	var lines := _describe()
	size = Vector2(WIDTH, lines.size() * LINE + 16.0)
	position = Vector2(free_width - WIDTH - 22.0, 22.0)
	if lines != _lines:
		_lines = lines
		queue_redraw()


## [tekst, kleur, doorgestreept]
func _describe() -> Array[Array]:
	var assignment := _round.assignment
	var total := assignment.targets.size()
	var result: Array[Array] = [[Texts.one("GOAL_TARGETS", {"done": total - assignment.remaining(), "total": total}), Stationery.INK, false]]
	if assignment.remaining() == 0:
		result.append([Texts.one("GOAL_LIFT"), Stationery.BLUE, false])
	var seen := _round.witnesses().size()
	if seen > 0:
		result.append([Texts.one("GOAL_WITNESSES", {"count": seen}), WARNING, false])
	if _round.vacancies() > 0:
		result.append([Texts.one("GOAL_EXTRA", {"count": _round.vacancies(),
				"amount": Career.euros(_round.vacancies() * OfficeRound.EXTRA_FEE)}), Stationery.PENCIL, seen > 0])
	return result


func _draw() -> void:
	draw_style_box(_card, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	for i in _lines.size():
		var at := Vector2(12.0, 8.0 + LINE * (i + 0.75))
		draw_string(font, at, _lines[i][0], HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 24.0, FONT_SIZE, _lines[i][1])
		if _lines[i][2]:
			var width := font.get_string_size(_lines[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			Stationery.line(self, at - Vector2(2, 4.5), at + Vector2(minf(width, WIDTH - 24.0) + 2.0, -4.5), WARNING, 1.6)
