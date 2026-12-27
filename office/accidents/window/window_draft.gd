class_name WindowDraft
extends Node3D
## De tocht door een kapot raam: papieren waaien van de bureaus, de jaloezie
## klappert en je hoort de wind. Verandert alleen `strength` (0 tot 1).

const SHEETS := 16
const DESK_REACH := 4.2
## Hier zit het laatste koordje van de jaloezie als hij losgescheurd is.
const LAST_CORD := Vector3(0.83, 0.0, 0.0)
const DESK_TOP := 0.77
const FLOOR := 0.012
## Zo ver van het raam blijven de papieren, gezien vanaf het raam.
const AREA := Rect2(-3.4, 0.35, 6.8, 4.4)
const WIND := preload("res://office/accidents/window/wind.wav")

class Sheet:
	var node: MeshInstance3D
	var velocity: Vector3
	var spin: Vector3
	var flies: bool = false
	var wait: float = 0.0


var strength: float = 0.0
var _shown: float = 0.0
var _frame: Transform3D
var _blinds: Node3D
var _blinds_rest: Transform3D
var _sheets: Array[Sheet] = []
var _time: float = 0.0
## 0: hangt gewoon. 1: hangt aan één koordje langs het kozijn.
var _torn: float = 0.0
var _rattle_left: float = 0.0
var _wind := AudioStreamPlayer3D.new()


func prepare(frame: Transform3D, blinds: Node3D) -> void:
	_frame = frame
	_blinds = blinds
	if _blinds:
		_blinds_rest = _blinds.transform
	var stream: AudioStreamWAV = WIND.duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	_wind.stream = stream
	_wind.unit_size = 7.0
	_wind.max_distance = 30.0
	add_child(_wind)
	_wind.global_position = frame * Vector3(0, 1.6, 0)


## Eén koordje breekt: hij zwaait opzij en laat de opening vrij.
func tear_blinds() -> void:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "_torn", 1.0, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Hoeveel papieren er nu in de lucht zijn.
func flying() -> int:
	return _sheets.filter(func(sheet: Sheet) -> bool: return sheet.flies).size()


func _physics_process(delta: float) -> void:
	_shown = move_toward(_shown, strength, delta * 1.6)
	if _shown <= 0.0:
		if _wind.playing:
			_wind.stop()
			if _blinds:
				_blinds.transform = _blinds_rest
		_drift(delta)
		return
	_time += delta
	if not _wind.playing:
		_wind.play()
	_wind.volume_db = linear_to_db(_shown) - 6.0
	if _sheets.is_empty():
		_lay_out()
	_flap(delta)
	_drift(delta)


## De onderkant waait naar binnen, met vlagen.
func _flap(delta: float) -> void:
	if _blinds == null:
		return
	var gust := 0.6 + 0.4 * sin(_time * 1.3) * sin(_time * 0.7 + 1.0)
	var angle := _shown * (0.25 + 0.75 * gust * (0.65 + 0.35 * sin(_time * 11.0) + 0.2 * sin(_time * 17.3)))
	var swing := _torn * (1.5 + 0.13 * gust * sin(_time * 4.1) + 0.05 * sin(_time * 13.0))
	var turn := Basis(Vector3.BACK, swing + 0.05 * _shown * sin(_time * 9.0)) \
			* Basis(Vector3.RIGHT, -angle * (1.0 - 0.6 * _torn))
	var pivot := LAST_CORD * _torn
	_blinds.transform = _blinds_rest * Transform3D(turn, pivot - turn * pivot)
	_rattle_left -= delta
	if _rattle_left <= 0.0:
		_rattle_left = randf_range(0.9, 2.6)
		Sfx.play(self, &"rattle", _blinds.global_position, linear_to_db(_shown) - 20.0, 1.5)


## Papieren op de bureaus in de buurt. Zijn die er niet, dan op de vloer.
func _lay_out() -> void:
	var desks := get_tree().get_nodes_in_group("workstations").filter(func(desk: Node3D) -> bool:
		return desk.global_position.distance_to(_frame.origin) < DESK_REACH)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.21, 0.004, 0.297)
	mesh.material = StandardMaterial3D.new()
	mesh.material.albedo_color = Color(0.74, 0.71, 0.6)
	for i in SHEETS:
		var sheet := Sheet.new()
		sheet.node = MeshInstance3D.new()
		sheet.node.mesh = mesh
		add_child(sheet.node)
		var at := _frame * Vector3(randf_range(-2.0, 2.0), FLOOR, randf_range(0.7, 2.5))
		if not desks.is_empty():
			at = desks[i % desks.size()].to_global(Vector3(randf_range(-0.6, 0.6), DESK_TOP, randf_range(-0.25, 0.25)))
		sheet.node.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), at)
		sheet.node.reset_physics_interpolation()
		# Bij weinig wind gaan alleen de eerste.
		sheet.wait = i * 0.12
		_sheets.append(sheet)


func _drift(delta: float) -> void:
	for i in _sheets.size():
		var sheet := _sheets[i]
		if sheet.flies:
			_fly(sheet, delta)
		elif i < roundi(SHEETS * _shown):
			sheet.wait -= delta
			if sheet.wait <= 0.0:
				_lift(sheet)


func _lift(sheet: Sheet) -> void:
	sheet.flies = true
	var place := _frame.affine_inverse() * sheet.node.global_position
	var middle := Vector3(-place.x * 0.35, 0.0, (2.2 - place.z) * 0.5)
	sheet.velocity = _frame.basis * (middle + Vector3(randf_range(-0.8, 0.8), randf_range(1.6, 2.9), randf_range(-0.5, 0.5)))
	sheet.spin = Vector3(randf_range(-7, 7), randf_range(-3, 3), randf_range(-7, 7))


func _fly(sheet: Sheet, delta: float) -> void:
	var node := sheet.node
	# Papier remt snel af en zakt dan zwalkend.
	sheet.velocity = sheet.velocity.lerp(Vector3(0.7 * sin(_time * 2.6 + node.get_index()), -0.75, 0.5 * cos(_time * 2.1 + node.get_index())), 1.0 - exp(-1.7 * delta))
	var place := _frame.affine_inverse() * (node.global_position + sheet.velocity * delta)
	place.x = clampf(place.x, AREA.position.x, AREA.end.x)
	place.z = clampf(place.z, AREA.position.y, AREA.end.y)
	node.global_position = _frame * place
	node.basis = (Basis.from_euler(sheet.spin * delta) * node.basis).orthonormalized()
	if place.y <= FLOOR:
		sheet.flies = false
		sheet.wait = randf_range(1.5, 9.0)
		place.y = FLOOR + 0.0005 * node.get_index()
		node.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), _frame * place)
