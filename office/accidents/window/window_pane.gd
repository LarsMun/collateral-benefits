class_name WindowPane
extends Node3D
## Laat het losse raam bewegen. De onderdelen blijven kinderen van LooseWindow;
## alleen hun plek verandert. De botsing blijft staan, ook als het raam weg is:
## zo komt er nooit een looproute of een speler door het gat.

const NOTE_FALL_TIME := 1.7
const FALL_TIME := 1.3

## Kieren: 0 is recht, 1 is het bijna-moment.
var sag: float = 0.0
var tremble: float = 0.0
var is_gone: bool = false

var _frame: Transform3D
var _parts: Dictionary[Node3D, Transform3D] = {}
var _note: Dictionary[Node3D, Transform3D] = {}
var _motion: Tween
var _note_motion: Tween


func prepare(window: Node3D, frame: Transform3D) -> void:
	_frame = frame
	for child in window.get_children():
		var part := child as Node3D
		if child is MeshInstance3D and child.name != "Note":
			_parts[part] = part.transform
		elif child is GeometryInstance3D:
			_note[part] = part.transform


## Vanaf hier ook buiten te zien.
func loosen() -> void:
	for part in _parts:
		OutsideLook.apply(part, _frame)


func _physics_process(_delta: float) -> void:
	if is_gone or (sag == 0.0 and tremble == 0.0):
		return
	var jitter := randf_range(-1.0, 1.0) * tremble
	_place(Transform3D(
			Basis.from_euler(Vector3(deg_to_rad(-7.0 * sag), 0.0, deg_to_rad(-6.5 * sag + 0.35 * jitter))),
			Vector3(0.0, -0.05 * sag, 0.006 * jitter)))


## Beweegt naar een scheefstand.
func sag_to(amount: float, time: float, bounce: bool = false) -> void:
	_start_motion()
	_motion.set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, "sag", amount, time)
	_motion.tween_callback(_settle)


## Een korte rilling, bijvoorbeeld van een klop op het kozijn.
func rattle(amount: float, time: float) -> void:
	tremble = amount
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "tremble", 0.0, time)
	tween.tween_callback(_settle)


## Alles terug op zijn plek, ook het briefje.
func restore() -> void:
	tremble = 0.0
	sag_to(0.0, 0.4)
	if _note_motion:
		_note_motion.kill()
	for part in _note:
		part.transform = _note[part]


## Het briefje dwarrelt naar de vloer.
func drop_note() -> void:
	if _note.is_empty() or _note.keys()[0].transform != _note.values()[0]:
		return # ligt al
	_note_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_note_motion.tween_method(_flutter, 0.0, 1.0, NOTE_FALL_TIME)


## Het raam kantelt naar buiten en is weg.
func fall_out() -> void:
	_start_motion()
	is_gone = true
	_motion.tween_method(_tumble, 0.0, FALL_TIME, FALL_TIME)
	_motion.tween_callback(func() -> void:
		for part in _parts:
			part.hide())


func _tumble(time: float) -> void:
	var out := minf(time / 0.35, 1.0)
	var dropped := maxf(time - 0.06, 0.0)
	var turn := Basis.from_euler(Vector3(-1.35 * out - 2.0 * dropped, 0.0, -0.11 - 0.8 * dropped))
	_place(Transform3D(turn, Vector3(-1.5, 0.0, -1.2) * minf(time / 0.5, 1.0) + Vector3.DOWN * 11.0 * dropped * dropped))


func _flutter(progress: float) -> void:
	# Met grote zwaaien heen en weer, steeds platter.
	var swing := sin(progress * 15.0) * (1.0 - progress)
	var at := Vector3(0.32 + 0.28 * swing + 0.25 * progress, 1.0, 0.0).lerp(Vector3(0.62, -0.425, 0.88), smoothstep(0.0, 1.0, progress))
	at.y = lerpf(1.0, -0.425, progress) + 0.08 * absf(swing)
	var turn := Basis.from_euler(Vector3(-PI / 2.0 * smoothstep(0.0, 0.5, progress), 0.5 * progress, 0.9 * swing))
	for part in _note:
		var lift := _note[part].origin.z - 0.03
		part.transform = Transform3D(turn, at + turn.z * lift)


func _place(move: Transform3D) -> void:
	for part in _parts:
		part.transform = move * _parts[part]


func _settle() -> void:
	if sag == 0.0 and tremble == 0.0 and not is_gone:
		_place(Transform3D.IDENTITY)


func _start_motion() -> void:
	if _motion:
		_motion.kill()
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
