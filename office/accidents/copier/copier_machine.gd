class_name CopierMachine
extends Node3D
## Het gedrag van het apparaat zelf: happende klep, motor, lampen en trek in
## papier. Alle maten zijn gezien vanaf het Copier-meubel (voorkant +Z).

const MOUTH := Vector3(-0.24, 1.06, 0.05)
const LAMP := Vector3(-0.94, 1.56, 0.25)
const AMBER := Color(1.0, 0.6, 0.15)
const SCAN := Color(0.8, 1.0, 0.93)
## Stand van de klep in graden: 0 is dicht, 90 rechtop.
const LID_REST := 34.0
const SHAKEN: Array[NodePath] = [^"Housing", ^"GlassPlate", ^"Sorter", ^"PaperDrawer", ^"Warning", ^"Note"]
const SHEET := preload("res://office/accidents/copier/sheet.wav")
const SCAN_SOUND := preload("res://office/accidents/copier/scan.wav")

## 0 is gewoon, 1 is uitgehongerd.
var hunger: float = 0.0
## Trillen, in meters. Zakt vanzelf weg.
var shudder: float = 0.0
var lid: float = LID_REST

var _copier: Node3D
var _rest: Dictionary[Node3D, Vector3] = {}
var _lid_hinge: Vector3
var _lid_tween: Tween
var _time: float = 0.0
var _next_sheet: float = 0.0
var _is_armed: bool = false
var _is_jammed: bool = false
var _scan_left: float = 0.0
var _scan_time: float = 1.0
var _paper: StandardMaterial3D

@onready var _motor: AudioStreamPlayer3D = $Motor
@onready var _bypass: Node3D = $Bypass
@onready var _lamp: MeshInstance3D = $Lamp
@onready var _lamp_light: OmniLight3D = $Lamp/Light
@onready var _scan_light: OmniLight3D = $ScanLight
@onready var _bar: MeshInstance3D = $Bar
@onready var _beam: MeshInstance3D = $Beam


func setup(copier: Node3D) -> void:
	_copier = copier
	for path in SHAKEN:
		var part := copier.get_node_or_null(path) as Node3D
		if part:
			_rest[part] = part.position
	_lid_hinge = copier.get_node("Lid").position
	_paper = preload("res://office/furniture/materials/paper.tres")
	_beam.mesh = _beam_mesh()
	_show_state()


func set_armed(on: bool) -> void:
	_is_armed = on
	if not on:
		calm()
	_show_state()


## Terug naar gewoon staan zoemen.
func calm() -> void:
	hunger = 0.0
	move_lid(LID_REST, 0.3)


## Voorgoed kapot, met een knipperend lampje.
func jam() -> void:
	_is_jammed = true
	hunger = 0.0
	_show_state()


func move_lid(degrees: float, time: float) -> void:
	_start_lid().tween_property(self, "lid", degrees, time)


func chomp(open: float, shut: float, after: float, volume_db: float = -8.0) -> void:
	var tween := _start_lid()
	tween.tween_property(self, "lid", open, 0.07)
	tween.tween_property(self, "lid", shut, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(Sfx.play.bind(self, &"slam", to_global(MOUTH), volume_db, 1.5))
	tween.tween_property(self, "lid", after, 0.14)


## Eén keer het licht onder de klep door.
func scan(time: float = 0.45) -> void:
	_scan_left = time
	_scan_time = time
	play(SCAN_SOUND, MOUTH, -2.0, 0.6 / time)


## Een vel dat van de vloer het apparaat in vliegt.
func eat_sheet() -> void:
	var sheet := MeshInstance3D.new()
	sheet.mesh = PlaneMesh.new()
	sheet.mesh.size = Vector2(0.24, 0.34)
	sheet.mesh.material = _paper
	add_child(sheet)
	var from := Vector3(randf_range(-1.1, 0.9), 0.03, randf_range(0.8, 1.9))
	var middle := from.lerp(MOUTH, 0.5) + Vector3(randf_range(-0.3, 0.3), 1.0, 0.2)
	var turn := Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-4, 4))
	var tween := sheet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var fly := func(weight: float) -> void:
		var at := from.bezier_interpolate(from.lerp(middle, 0.7), middle, MOUTH, weight)
		sheet.transform = Transform3D(Basis.from_euler(turn * (1.0 - weight)), at)
	fly.call(0.0)
	sheet.reset_physics_interpolation()
	tween.tween_method(fly, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		play(SHEET, MOUTH, -4.0, randf_range(0.9, 1.2))
		sheet.queue_free())
	# De klep hapt op het moment dat het vel aankomt.
	var bite := _start_lid()
	bite.tween_property(self, "lid", 58.0, 0.36)
	bite.tween_property(self, "lid", 10.0, 0.08)
	bite.tween_callback(Sfx.play.bind(self, &"slam", to_global(MOUTH), -14.0, 1.8))
	bite.tween_property(self, "lid", LID_REST, 0.12)


func play(stream: AudioStream, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.position = at
	speaker.autoplay = true
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)


func _physics_process(delta: float) -> void:
	if _copier == null:
		return
	_time += delta
	_run_motor(delta)
	_blink()
	_draw_scan(delta)
	shudder = move_toward(shudder, 0.0, delta * 0.05)
	var amount := maxf(shudder, hunger * 0.009)
	var jitter := Vector3(randf_range(-1, 1), randf_range(0, 0.7), randf_range(-1, 1)) * amount
	for part in _rest:
		part.position = _rest[part] + jitter
	(_copier.get_node("Lid") as Node3D).transform = Transform3D(
			Basis(Vector3.RIGHT, deg_to_rad(-lid)), _lid_hinge + jitter)
	if hunger > 0.0:
		_next_sheet -= delta
		if _next_sheet <= 0.0:
			_next_sheet = lerpf(0.62, 0.3, hunger)
			eat_sheet()
	else:
		_next_sheet = 0.0


## Hoe meer trek, hoe dieper en harder hij bromt.
func _run_motor(delta: float) -> void:
	var goal := 0.0
	if hunger > 0.0:
		goal = 0.55 + 0.45 * hunger
	elif _is_armed and not _is_jammed:
		goal = 0.16
	var level := move_toward(db_to_linear(_motor.volume_db), goal, delta * 1.6)
	_motor.volume_db = linear_to_db(maxf(level, 0.001))
	_motor.pitch_scale = lerpf(1.25, 0.72, hunger)
	if level > 0.002 and not _motor.playing:
		_motor.play()
	elif level <= 0.002 and _motor.playing:
		_motor.stop()


func _blink() -> void:
	if not _lamp.visible:
		return
	var pace := 5.0 if _is_jammed else lerpf(1.2, 9.0, hunger)
	var on := fmod(_time * pace, 1.0) < 0.5
	_lamp.transparency = 0.0 if on else 0.85
	_lamp_light.light_energy = (1.1 + hunger) if on else 0.0


func _draw_scan(delta: float) -> void:
	_scan_left = maxf(_scan_left - delta, 0.0)
	var on := _scan_left > 0.0
	_bar.visible = on
	_beam.visible = on
	_scan_light.visible = on
	if on:
		var progress := 1.0 - _scan_left / _scan_time
		var strength := sin(PI * progress)
		_bar.position.x = lerpf(-0.66, 0.18, progress)
		_beam.position.x = _bar.position.x
		_beam.transparency = 1.0 - 0.7 * strength
		_scan_light.position.x = _bar.position.x
		_scan_light.light_energy = 2.4 * strength


func _show_state() -> void:
	_bypass.visible = _is_armed
	_lamp.visible = _is_armed or _is_jammed


func _start_lid() -> Tween:
	if _lid_tween:
		_lid_tween.kill()
	_lid_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return _lid_tween


## Waaier van licht die door de kier onder de klep naar buiten valt.
static func _beam_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var corners: Array = [
			[Vector3(0.03 * side, 0, -0.26), 0.75], [Vector3(0.03 * side, 0, 0.26), 0.75],
			[Vector3(0.3 * side, 1.1, 0.62), 0.0], [Vector3(0.3 * side, 1.1, -0.3), 0.0]]
		for i: int in [0, 1, 2, 0, 2, 3]:
			tool.set_color(Color(SCAN, corners[i][1]))
			tool.add_vertex(corners[i][0])
	return tool.commit()
