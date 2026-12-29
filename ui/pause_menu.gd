class_name PauseMenu
extends CanvasLayer
## Pause with Escape: resume, restart, language, start over completely and quit.

const PAPER := Color("e8e4d5")
const INK := Color("2b2929")
const BLUE := Color("2f4f73")

## Off in tests: there the current scene is the test runner.
var reloads_scene: bool = true

var _root: Control
var _continue: Button
var _start_over: Button
## Asks whether the player really wants to start over.
var _confirm: Control
var _no: Button


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _root.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	get_tree().paused = false


func open() -> void:
	_root.show()
	get_tree().paused = true
	_continue.grab_focus()


func close() -> void:
	_root.hide()
	cancel_start_over()
	get_tree().paused = false


func choose_language(code: String) -> void:
	if code != Settings.language:
		Settings.set_language(code)
		restart()


func choose_level(number: int) -> void:
	Career.level = number
	Career.save()
	restart()


## Asks for confirmation first; assignment and balance stay until the player says yes.
func ask_start_over() -> void:
	_start_over.hide()
	_confirm.show()
	_no.grab_focus.call_deferred()


func cancel_start_over() -> void:
	_confirm.hide()
	_start_over.show()
	_start_over.grab_focus.call_deferred()


func start_over() -> void:
	Career.reset()
	restart()


func restart() -> void:
	close()
	if reloads_scene:
		get_tree().reload_current_scene.call_deferred()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size.x = 440.0
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(3)
	paper.set_content_margin_all(34)
	sheet.add_theme_stylebox_override("panel", paper)
	center.add_child(sheet)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	sheet.add_child(rows)

	rows.add_child(_label("MENU_FORM", 14, Color("55524c")))
	rows.add_child(_label("MENU_TITLE", 30, INK))
	rows.add_child(HSeparator.new())
	_continue = _button("MENU_CONTINUE", close)
	rows.add_child(_continue)
	rows.add_child(_button("MENU_RESTART", restart))
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 14)
	levels.add_child(_label("MENU_ASSIGNMENT", 19, INK))
	for number in range(1, Career.TARGETS.size() + 1):
		var choice := _button(str(number), choose_level.bind(number))
		choice.toggle_mode = true
		choice.button_pressed = number == Career.level
		levels.add_child(choice)
	rows.add_child(levels)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	line.add_child(_label("MENU_LANGUAGE", 19, INK))
	for code in Settings.LANGUAGES:
		var choice := _button(Settings.LANGUAGES[code], choose_language.bind(code))
		choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		choice.toggle_mode = true
		choice.button_pressed = code == Settings.language
		line.add_child(choice)
	rows.add_child(line)
	rows.add_child(_label("MENU_LANGUAGE_NOTE", 13, Color("55524c")))
	_start_over = _button("MENU_START_OVER", ask_start_over)
	rows.add_child(_start_over)
	var confirm := VBoxContainer.new()
	confirm.add_child(_label("MENU_START_OVER_ASK", 15, INK))
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 14)
	answers.add_child(_button("MENU_START_OVER_YES", start_over))
	_no = _button("MENU_START_OVER_NO", cancel_start_over)
	answers.add_child(_no)
	confirm.add_child(answers)
	confirm.hide()
	rows.add_child(confirm)
	_confirm = confirm
	rows.add_child(_button("MENU_QUIT", func() -> void: get_tree().quit()))


func _label(key: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = key
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = key
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(BLUE, {"normal": 0.0, "hover": 0.12, "pressed": 0.22,
				"hover_pressed": 0.28, "focus": 0.0}[state])
		box.border_color = Color(BLUE, 0.7)
		box.border_width_bottom = 2 if state in ["focus", "pressed", "hover_pressed"] else 0
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		button.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		button.add_theme_color_override(state, BLUE)
	button.pressed.connect(action)
	return button
