class_name Clipboard
extends CanvasLayer
## Het klembord van de speler. Tab opent en sluit; het spel loopt gewoon door.

enum Tab { DOSSIER, MAP, NOTES, PLAN }

const SLIDE_TIME := 0.28
## Zoveel schuift de camera op, zodat de speler in het vrije deel blijft.
const CAMERA_OFFSET := 0.5
const TAB_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]

## Losse scène met een functie show_dossier(dossier). Mag nog ontbreken.
@export_file("*.tscn") var dossier_page_path: String = "res://dossier/dossier_page.tscn"

var is_open: bool = false
var tab: Tab = Tab.DOSSIER

var _dossier_page: Control
var _shown_dossier: Variant
var _slide: Tween
var _shown: float = 0.0
var _notebook: Notebook
var _plan: AccidentPlan

@onready var _board: Control = $Board
@onready var _tabs: Array[Node] = $Board/Tabs.get_children()
@onready var _pages: Array[Node] = $Board/Pages.get_children()
@onready var _dossier: Control = $Board/Pages/Dossier
@onready var _no_dossier: Control = $Board/Pages/Dossier/Empty
@onready var _no_notes: Control = $Board/Pages/Notes/Empty
@onready var _note_list: VBoxContainer = $Board/Pages/Notes/Scroll/List
@onready var _plan_sheet: PlanSheet = $Board/Pages/Plan
@onready var _open_left: float = _board.offset_left
@onready var _width: float = _board.offset_right - _board.offset_left


func _ready() -> void:
	add_to_group("clipboard")
	for i in _tabs.size():
		(_tabs[i] as Button).pressed.connect(show_tab.bind(i))
	_place(0.0)
	_board.visible = false


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("clipboard"):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event is InputEventKey and event.pressed and not event.echo:
		var index := TAB_KEYS.find((event as InputEventKey).physical_keycode)
		if index >= 0:
			show_tab(index)
			get_viewport().set_input_as_handled()


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	if is_open or (player != null and not player.is_active()):
		return
	is_open = true
	_follow_notebook(player)
	show_tab(tab)
	_board.visible = true
	_slide_to(1.0)
	get_tree().call_group("camera_rig", "set_side_offset", CAMERA_OFFSET)


func close() -> void:
	if is_open:
		is_open = false
		_slide_to(0.0)
		get_tree().call_group("camera_rig", "set_side_offset", 0.0)


func show_tab(index: Tab) -> void:
	tab = index
	for i in _pages.size():
		_pages[i].visible = i == tab
		(_tabs[i] as Button).set_pressed_no_signal(i == tab)
	match tab:
		Tab.DOSSIER: _fill_dossier()
		Tab.NOTES: _fill_notes()
		Tab.PLAN: _fill_plan()


## Tot hier (vanaf links) is het beeld vrij.
func free_width() -> float:
	return _board.position.x if _board.visible else _board.get_viewport_rect().size.x


func _slide_to(goal: float) -> void:
	Sfx.play_ui(self, &"pickup", -20.0)
	if _slide != null:
		_slide.kill()
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_method(_place, _shown, goal, SLIDE_TIME)
	if goal == 0.0:
		_slide.tween_callback(_board.hide)


## 0 is buiten beeld, 1 is op zijn plek.
func _place(shown: float) -> void:
	_shown = shown
	var hidden_left := 20.0 # ruimte voor de schaduw
	_board.offset_left = lerpf(hidden_left, _open_left, shown)
	_board.offset_right = _board.offset_left + _width


func _fill_dossier() -> void:
	var assignment := get_tree().get_first_node_in_group("assignment")
	var dossier: Variant = assignment.get("dossier") if assignment != null else null
	if _dossier_page == null and dossier != null and ResourceLoader.exists(dossier_page_path):
		_dossier_page = (load(dossier_page_path) as PackedScene).instantiate()
		_dossier_page.custom_minimum_size = Vector2.ZERO # schaalt mee met het vel
		_dossier.add_child(_dossier_page)
		_dossier_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var is_ready := _dossier_page != null and dossier != null
	_no_dossier.visible = not is_ready
	if _dossier_page != null:
		_dossier_page.visible = is_ready
	if is_ready and dossier != _shown_dossier:
		_shown_dossier = dossier
		_dossier_page.call("show_dossier", dossier)


func _fill_plan() -> void:
	var plan := get_tree().get_first_node_in_group("accident_plan") as AccidentPlan
	if plan != _plan:
		_plan = plan
		plan.step_completed.connect(_on_step_completed.unbind(1))
	_plan_sheet.show_plan(plan)


func _on_step_completed() -> void:
	if is_open and tab == Tab.PLAN:
		_fill_plan()


func _follow_notebook(player: Consultant) -> void:
	if player == null or player.notebook == _notebook:
		return
	_notebook = player.notebook
	_notebook.changed.connect(_on_notebook_changed)


func _on_notebook_changed() -> void:
	if is_open and tab == Tab.NOTES:
		_fill_notes()


func _fill_notes() -> void:
	for row in _note_list.get_children():
		_note_list.remove_child(row)
		row.queue_free()
	var entries: Array[Notebook.Entry] = []
	if _notebook != null:
		entries = _notebook.entries
	_no_notes.visible = entries.is_empty()
	for entry in entries:
		var row := NoteRow.new(entry)
		row.mark_pressed.connect(_notebook.toggle_mark)
		_note_list.add_child(row)
