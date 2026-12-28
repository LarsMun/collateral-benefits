class_name OfficeHud
extends CanvasLayer
## Alles wat over het beeld heen komt: prompt, tekstballonnen, meldingen van de
## AI en het eindscherm. Aanroepen kan ook via de groep:
## get_tree().call_group("office_hud", "announce", "tekst").

const Bubble := preload("res://ui/office_hud_bubble.gd")
const PromptTag := preload("res://ui/office_hud_prompt.gd")
const ZoneMark := preload("res://ui/office_hud_zone.gd")
const Pocket := preload("res://ui/office_hud_pocket.gd")
const Goals := preload("res://ui/office_hud_goals.gd")
const FitnessCard := preload("res://ui/office_hud_fitness.gd")

const EDGE := 10.0
const TYPE_SPEED := 45.0
const END_DELAY := 0.9

var _messages: Array[String] = []
var _message_left: float = 0.0
var _has_ended: bool = false

@onready var _bubbles: Control = $Bubbles
@onready var _prompt: PromptTag = $Prompt
@onready var _zones: Control = $Zones
@onready var _pocket: Pocket = $Pocket
@onready var _fitness: FitnessCard = $Fitness
@onready var _goals: Goals = $Goals
@onready var _announcement: Control = $Announcement
@onready var _announcement_text: Label = $Announcement/Margin/Line/Text
@onready var _end_screen: Control = $EndScreen
@onready var _end_title: Label = $EndScreen/Center/Form/Margin/Lines/Title
@onready var _end_body: Label = $EndScreen/Center/Form/Margin/Lines/Body
@onready var _end_hint: Label = $EndScreen/Center/Form/Margin/Lines/Bottom/Hint
@onready var _end_stamp: Label = $EndScreen/Center/Form/Margin/Lines/Bottom/Stamp


func _ready() -> void:
	add_to_group("office_hud")
	Events.player_caught.connect(_on_player_caught)
	_end_stamp.get_parent().sort_children.connect(_tilt_stamp)


## Korte melding van de AI onderin. Meer tegelijk komen na elkaar.
func announce(text: String) -> void:
	_messages.append(text)


## Tekstballon boven iemand. Per persoon één tegelijk.
func say(speaker: Node3D, text: String, seconds: float = 2.8) -> void:
	for bubble: Bubble in _bubbles.get_children():
		if bubble.speaker == speaker:
			bubble.queue_free()
	_bubbles.add_child(Bubble.new(speaker, text, seconds))


## Het formulier aan het eind van een ronde, goed of slecht. De eerste keer telt.
## Titel, stempel en `hint` (wat R nu doet) zijn codes, de regels zijn al vertaald.
func show_end(title: String, stamp: String, lines: Array[String], hint: String = "END_RESTART") -> void:
	if _has_ended:
		return
	_has_ended = true
	_end_title.text = title
	_end_stamp.text = stamp
	_end_hint.text = hint
	_end_body.text = "\n".join(lines)
	_end_screen.modulate.a = 0.0
	_end_screen.visible = true
	Sfx.play_ui(self, &"stamp", -4.0)
	create_tween().tween_property(_end_screen, "modulate:a", 1.0, 0.4).set_delay(END_DELAY)


func _input(event: InputEvent) -> void:
	if _has_ended and event.is_action_pressed("restart"):
		# Ook het level luistert naar R; één keer herladen is genoeg.
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene.call_deferred()


func _process(delta: float) -> void:
	_update_prompt()
	_update_zones()
	_update_pocket()
	_fitness.follow(get_tree().get_first_node_in_group("player") as Consultant, delta)
	var clipboard := get_tree().get_first_node_in_group("clipboard") as Clipboard
	_goals.follow(get_tree().get_first_node_in_group("office_round") as OfficeRound,
			clipboard.free_width() if clipboard != null else _end_screen.size.x)
	for bubble: Bubble in _bubbles.get_children():
		if is_instance_valid(bubble.speaker):
			_place_above(bubble, _head_of(bubble.speaker), Bubble.TAIL + 4.0)
			if _prompt.visible and _prompt.get_rect().intersects(bubble.get_rect()):
				bubble.position.y = _prompt.position.y - bubble.size.y - Bubble.TAIL - 4.0
	_update_announcement(delta)


func _update_prompt() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	if player == null or player.pencil.prompt.is_empty():
		_prompt.visible = false
		return
	_prompt.show_prompt(player.pencil.prompt, player.pencil.progress)
	_place_above(_prompt, player.pencil.focus, 26.0)
	# Niet voor het gezicht van de speler hangen.
	var head := _to_screen(_head_of(player))
	var is_beside := head.x < _prompt.position.x - 10.0 or head.x > _prompt.get_rect().end.x + 10.0
	if not is_beside:
		_prompt.position.y = maxf(EDGE, minf(_prompt.position.y, head.y - _prompt.size.y - 4.0))


## Tekentjes op een lichaam: hier kan ook iets als je er dichterbij gaat staan.
func _update_zones() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var others: Array[Sabotage] = []
	if player != null:
		others = player.pencil.alternatives
	for i in _zones.get_child_count():
		var mark: ZoneMark = _zones.get_child(i)
		mark.visible = i < others.size() and is_instance_valid(others[i])
		if mark.visible:
			mark.show_icon((others[i] as PersonSabotage).icon)
			mark.position = _to_screen(others[i].global_position) - mark.size / 2.0


## Wat de speler bij zich heeft, rechtsonder, naast een open klembord.
func _update_pocket() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var items := player.get_node_or_null("Items") as Items if player != null else null
	var held: Array[StringName] = []
	if items != null:
		held = items.held
	_pocket.show_items(held)
	var width := _end_screen.size.x
	var clipboard := get_tree().get_first_node_in_group("clipboard") as Clipboard
	if clipboard != null:
		width = minf(width, clipboard.free_width())
	_pocket.position = Vector2(width, _end_screen.size.y) - _pocket.size - Vector2(22, 22)


func _update_announcement(delta: float) -> void:
	_message_left -= delta
	if _message_left <= 0.0:
		_announcement.visible = false
		if _messages.is_empty():
			return
		_announcement_text.text = _messages.pop_front()
		_announcement_text.visible_characters = 0
		_message_left = 2.5 + _announcement_text.text.length() * 0.06
		_announcement.visible = true
		Sfx.play_ui(self, &"hack", -22.0)
	var typed := _announcement_text.visible_ratio * _announcement_text.text.length()
	_announcement_text.visible_ratio = minf(1.0,
			(typed + TYPE_SPEED * delta) / maxf(_announcement_text.text.length(), 1.0))


## Zet iets op het scherm boven een plek in de wereld, binnen het vrije beeld.
func _place_above(control: Control, point: Vector3, gap: float) -> void:
	var limit := _end_screen.size
	var clipboard := get_tree().get_first_node_in_group("clipboard") as Clipboard
	if clipboard != null:
		limit.x = minf(limit.x, clipboard.free_width())
	var place := _to_screen(point) - Vector2(control.size.x / 2.0, control.size.y + gap)
	var highest := (limit - control.size - Vector2(EDGE, EDGE)).max(Vector2(EDGE, EDGE))
	control.position = place.clamp(Vector2(EDGE, EDGE), highest)


func _to_screen(point: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	return camera.unproject_position(point) if camera != null else Vector2.ZERO


func _head_of(speaker: Node3D) -> Vector3:
	return speaker.get_global_transform_interpolated().origin + Vector3.UP * 1.95


func _on_player_caught(_guard: Person) -> void:
	show_end("END_INTERRUPTED", "END_STAMP_OPEN", [Texts.pick("END_CAUGHT")])


## De rij zet hem bij elke indeling weer recht.
func _tilt_stamp() -> void:
	_end_stamp.pivot_offset = _end_stamp.size / 2.0
	_end_stamp.rotation = -0.07
