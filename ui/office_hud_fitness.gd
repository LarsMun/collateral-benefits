extends Control
## Linksboven een kaartje met zijn potloden en zijn inzetbaarheid. Alleen te
## zien als er gevochten wordt of als er iets ontbreekt. Tekent ook de donkere
## rand om het beeld na een klap.

const CARD := Rect2(22, 22, 168, 74)
const FADE := 5.0
const HURT_TIME := 0.45
const FONT_SIZE := 12
const HURT_COLOR := Color(0.36, 0.012, 0.012)

var shown: float = 0.0

var _pencils: int = Fight.PENCILS
var _strokes: float = Fitness.STROKES
var _hurt_left: float = 0.0
## Naam van wat hij opgepakt heeft, of leeg.
var _weapon: String = ""
var _weapon_hint: String = ""
var _player: Consultant
var _card := StyleBoxFlat.new()
var _edge := GradientTexture2D.new()


func _ready() -> void:
	_card.bg_color = Stationery.PAPER
	_card.set_corner_radius_all(4)
	_card.shadow_color = Color(0, 0, 0, 0.45)
	_card.shadow_size = 4
	_card.shadow_offset = Vector2(0, 1)
	var gradient := Gradient.new()
	gradient.offsets = [0.72, 1.0]
	gradient.colors = [Color(HURT_COLOR, 0.0), Color(HURT_COLOR, 0.42)]
	_edge.gradient = gradient
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.05, 0.5)


func follow(player: Consultant, delta: float) -> void:
	if player != _player:
		_player = player
		if player != null:
			player.fitness.hurt.connect(func() -> void: _hurt_left = HURT_TIME)
	var is_needed := false
	if player != null:
		_pencils = player.fight.pencils
		_strokes = player.fitness.strokes()
		var fight := player.fight
		_weapon = "" if fight.weapon == null else Texts.one("HUD_HIDDEN" if fight.is_hidden else "HUD_IN_HAND", {"item": Weapon.name_of(fight.weapon)})
		_weapon_hint = "" if fight.weapon == null or not Weapon.can_hide(fight.weapon) else Texts.one("HUD_DRAW" if fight.is_hidden else "HUD_HIDE")
		is_needed = player.fight.is_engaged() or _weapon != "" or _pencils < Fight.PENCILS or _strokes < Fitness.STROKES - 0.01
	var before := shown
	shown = move_toward(shown, 1.0 if is_needed else 0.0, FADE * delta)
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	if shown > 0.0 or before > 0.0 or _hurt_left > 0.0:
		queue_redraw()


func _draw() -> void:
	if _hurt_left > 0.0:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, _hurt_left / HURT_TIME))
	if shown == 0.0:
		return
	# Schuift van boven in beeld, zoals een kaartje onder een klem.
	draw_set_transform(CARD.position + Vector2(0, (shown - 1.0) * (CARD.end.y + 10.0)))
	draw_style_box(_card, Rect2(Vector2.ZERO, CARD.size + Vector2(0, 0 if _weapon == "" else 20 if _weapon_hint == "" else 37)))
	if _weapon != "":
		draw_string(get_theme_default_font(), Vector2(12, CARD.size.y + 9), _weapon,
				HORIZONTAL_ALIGNMENT_LEFT, CARD.size.x - 24, FONT_SIZE, Stationery.INK)
		draw_string(get_theme_default_font(), Vector2(12, CARD.size.y + 26), _weapon_hint,
				HORIZONTAL_ALIGNMENT_LEFT, CARD.size.x - 24, FONT_SIZE, Stationery.BLUE)
	for i in Fight.PENCILS:
		_draw_pencil(Vector2(14, 13 + i * 9), i < _pencils)
	draw_string(get_theme_default_font(), Vector2(12, 50), Texts.one("HUD_FITNESS"),
			HORIZONTAL_ALIGNMENT_LEFT, CARD.size.x - 24, FONT_SIZE, Stationery.PENCIL)
	var width := (CARD.size.x - 24.0 - 2.0 * 6.0) / Fitness.STROKES
	for i in Fitness.STROKES:
		var from := Vector2(12.0 + i * (width + 6.0), 61)
		Stationery.line(self, from, from + Vector2(width, 0), Stationery.FAINT, 1.2)
		var share := clampf(_strokes - i, 0.0, 1.0)
		if share > 0.02:
			Stationery.line(self, from, from + Vector2(width * share, 0), Stationery.INK, 4.5)
	draw_set_transform(Vector2.ZERO)


## Liggend, met de punt naar rechts. Weg is alleen nog een omtrek.
func _draw_pencil(at: Vector2, is_there: bool) -> void:
	var body := Rect2(at + Vector2(9, -2.5), Vector2(100, 5))
	var tip: PackedVector2Array = [body.end - Vector2(0, 5), body.end + Vector2(13, -2.5), body.end]
	if not is_there:
		draw_line(at, body.end + Vector2(13, -2.5), Stationery.FAINT, 1.0, true)
		return
	draw_rect(Rect2(at + Vector2(0, -2.5), Vector2(6, 5)), Color("c98d8d"))
	draw_rect(Rect2(at + Vector2(6, -2.5), Vector2(3, 5)), Color("8d9796"))
	draw_rect(body, Color("c0933a"))
	draw_colored_polygon(tip, Color("c4a266"))
	draw_line(body.end + Vector2(8, -2.5), body.end + Vector2(13, -2.5), Stationery.INK, 2.0, true)
