class_name Clipboard
extends CanvasLayer
## The player's clipboard. Tab opens and closes it; the game just keeps running.

enum Tab { DOSSIER, MAP, NOTES, PLAN }

const SLIDE_TIME := 0.28
## The camera shifts this much, so that the player stays in the free part.
const CAMERA_OFFSET := 0.5
const TAB_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]

## Separate scene with a function show_dossier(dossier). May still be missing.
@export_file("*.tscn") var dossier_page_path: String = "res://dossier/dossier_page.tscn"

var is_open: bool = false
var tab: Tab = Tab.DOSSIER

var _dossier_page: Control
var _shown_dossier: Variant
## Which dossier is on top, if there are more. -1: the first one still open.
var _dossier_index: int = -1
var _pager: HBoxContainer
var _slide: Tween
var _shown: float = 0.0
var _notebook: Notebook
var _plan_index: int = 0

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
	PeopleEvents.player_stopped.connect(close)
	for i in _tabs.size():
		(_tabs[i] as Button).pressed.connect(show_tab.bind(i))
	_place(0.0)
	_board.visible = false
	# Only after the assignment itself, which updates on the same signal.
	PeopleEvents.person_died.connect(_refresh_dossier.unbind(2), CONNECT_DEFERRED)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("clipboard"):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event is InputEventKey and event.pressed and not event.echo:
		var index := TAB_KEYS.find((event as InputEventKey).physical_keycode)
		if index >= 0:
			if index == Tab.DOSSIER and tab == Tab.DOSSIER:
				turn_dossier(1)
			elif index == Tab.PLAN and tab == Tab.PLAN:
				_plan_index += 1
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


## Up to here (from the left) the view is free.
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


## 0 is off screen, 1 is in place.
func _place(shown: float) -> void:
	_shown = shown
	var hidden_left := 20.0 # room for the shadow
	_board.offset_left = lerpf(hidden_left, _open_left, shown)
	_board.offset_right = _board.offset_left + _width


func _fill_dossier() -> void:
	var assignment := get_tree().get_first_node_in_group("assignment")
	var dossier: Variant = assignment.get("dossier") if assignment != null else null
	var is_closed := false
	if assignment is Assignment:
		var several := (assignment as Assignment).dossiers
		if _dossier_index >= 0 and _dossier_index < several.size():
			dossier = several[_dossier_index]
		is_closed = dossier != null and (assignment as Assignment).is_done(dossier.target)
		if (assignment as Assignment).is_everyone():
			(_no_dossier as Label).text = Texts.one("CLIPBOARD_EVERYONE", {"count": (assignment as Assignment).remaining()})
	if _dossier_page == null and dossier != null and ResourceLoader.exists(dossier_page_path):
		_dossier_page = (load(dossier_page_path) as PackedScene).instantiate()
		_dossier_page.custom_minimum_size = Vector2.ZERO # scales with the sheet
		_dossier.add_child(_dossier_page)
		_dossier_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if assignment is Assignment:
		_show_pager((assignment as Assignment).dossiers, dossier)
	var is_ready := _dossier_page != null and dossier != null
	_no_dossier.visible = not is_ready
	if _dossier_page != null:
		_dossier_page.visible = is_ready
	if is_ready and dossier != _shown_dossier:
		_shown_dossier = dossier
		_dossier_page.call("show_dossier", dossier)
	if is_ready and _dossier_page is DossierPage:
		(_dossier_page as DossierPage).set_closed(is_closed)


## Someone died while the dossier is on top. The sheet stays there, so that
## you see the stamp; opening then just shows the next one.
func _refresh_dossier() -> void:
	if not is_open or tab != Tab.DOSSIER:
		return
	var assignment := get_tree().get_first_node_in_group("assignment") as Assignment
	if assignment == null:
		return
	var chosen := _dossier_index
	if chosen < 0:
		_dossier_index = assignment.dossiers.find(_shown_dossier)
	_fill_dossier()
	_dossier_index = chosen


## Pages through the dossiers, wrapping around.
func turn_dossier(step: int) -> void:
	var assignment := get_tree().get_first_node_in_group("assignment") as Assignment
	if assignment == null or assignment.dossiers.size() < 2:
		return
	var now := _dossier_index if _dossier_index >= 0 else assignment.dossiers.find(assignment.dossier)
	_dossier_index = posmod(now + step, assignment.dossiers.size())
	Sfx.play_ui(self, &"pickup", -24.0)
	_fill_dossier()


## Under the sheet, only if there is more than one dossier.
func _show_pager(several: Array[Dossier], shown: Variant) -> void:
	if several.size() < 2:
		return
	if _pager == null:
		_pager = HBoxContainer.new()
		_pager.alignment = BoxContainer.ALIGNMENT_CENTER
		_dossier.add_child(_pager)
		_pager.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_pager.offset_top = -30.0
		for step: int in [-1, 0, 1]:
			if step == 0:
				var label := Label.new()
				label.name = "Count"
				label.custom_minimum_size.x = 150.0
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_pager.add_child(label)
				continue
			var button := Button.new()
			button.text = "<" if step < 0 else ">"
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size.x = 34.0
			button.pressed.connect(turn_dossier.bind(step))
			_pager.add_child(button)
	(_pager.get_node("Count") as Label).text = Texts.one("CLIPBOARD_DOSSIER_COUNT", {"number": several.find(shown) + 1, "total": several.size()})
	if _dossier_page != null:
		_dossier_page.offset_bottom = -34.0


func _fill_plan() -> void:
	var plans := get_tree().get_nodes_in_group("accident_plan")
	for plan: AccidentPlan in plans:
		if not plan.step_completed.is_connected(_on_step_completed):
			plan.step_completed.connect(_on_step_completed.unbind(1))
	_plan_index = posmod(_plan_index, maxi(plans.size(), 1))
	_plan_sheet.show_plan(null if plans.is_empty() else plans[_plan_index], _plan_index + 1, plans.size())
	if plans.size() > 1:
		_plan_sheet.add_child(_make_pager(turn_plan))


## Pages through the plans, wrapping around.
func turn_plan(step: int) -> void:
	_plan_index += step
	Sfx.play_ui(self, &"pickup", -24.0)
	_fill_plan.call_deferred()


## A small arrow back and one forward.
func _make_pager(turn: Callable) -> HBoxContainer:
	var pager := HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 120)
	for step: int in [-1, 1]:
		var button := Button.new()
		button.text = "<" if step < 0 else ">"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 34.0
		button.pressed.connect(turn.bind(step))
		pager.add_child(button)
	return pager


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
