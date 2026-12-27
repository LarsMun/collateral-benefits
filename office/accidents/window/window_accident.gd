class_name WindowAccident
extends Accident
## Losgemaakte sponning. Wie bij het raam staat, gaat er na een tijdje tegenaan
## hangen. De eerste keer zet hij het nog netjes terug, daarna gaat hij mee.
## Zet deze scène als kind in LooseWindow.

## Voor de ongevallenmelding. {naam} is het slachtoffer.
const REPORTS: Array[String] = [
	"{naam} heeft het pand verlaten via een niet aangewezen uitgang. Graag de volgende keer uitklokken.",
	"Melding 4471 (raam zit los) is afgehandeld. Met dank aan {naam} voor het testen.",
	"{naam} zocht frisse lucht en heeft die ruimschoots gevonden.",
	"{naam} werkt met ingang van heden op de begane grond.",
	"Wij hebben een open raambeleid. {naam} heeft daar als eerste volledig gebruik van gemaakt.",
	"{naam} is vandaag boven verwachting ver naar buiten getreden. Er is een parkeerplaats vrijgekomen, en een bezet geraakt.",
	"Op het briefje stond: niet leunen. {naam} is doorverwezen naar de cursus begrijpend lezen.",
]

## Vloer tot onderkant van het raam.
const SILL := 0.45
## Zo ver van het raam staat hij als hij begint te leunen; hoort bij WindowClips.
const STAND := 1.04
const INSIDE := 0.4
const TURN_TIME := 0.4
const FIRST_BUILDUP := 3.1
const NEXT_BUILDUP := 2.5
const NEAR_MISS_TIME := 3.5
const SHUFFLE_SPEED := 1.1

const CREAK := preload("res://office/accidents/window/creak.wav")
const KNOCK := preload("res://office/accidents/window/knock.wav")

## Zo lang staat iemand rustig te kijken voordat hij gaat leunen.
@export var settle_time: float = 1.5
## Leeg: de jaloezie die in het omhulsel voor het losse raam hangt.
@export var blinds: Node3D

## Op de vloer onder het raam, met +Z naar binnen.
var _frame: Transform3D
var _leaner: Person
var _spot: Spot
var _is_leaning: bool = false
var _calm: float = 0.0
var _pause: float = 0.0
var _yaw: float = 0.0
var _script: Tween

@onready var _pane: WindowPane = $Pane
@onready var _draft: WindowDraft = $Draft
@onready var _gap: WindowGap = $Gap
@onready var _dust: CPUParticles3D = $Dust


func _ready() -> void:
	var window: Node3D = get_parent()
	if blinds == null:
		blinds = window.get_node_or_null("../Windows/LooseWindowBlinds")
	var inward := window.global_basis.z
	_frame = Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.z)),
			window.global_position + Vector3.DOWN * SILL)
	# Iets naar binnen, anders denkt de camera dat het op de gang gebeurt.
	global_transform = _frame.translated_local(Vector3(0.0, 0.0, INSIDE))
	_pane.prepare(window, _frame)
	_draft.prepare(_frame, blinds)
	_gap.prepare(self, _frame)
	WindowClips.library(&"men")
	WindowClips.library(&"women")
	_calm = settle_time


func arm() -> void:
	super()
	if phase == Phase.ARMED:
		_pane.loosen()
		_pane.rattle(1.0, 0.5)


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_let_go()
		_pane.restore()


func _physics_process(delta: float) -> void:
	if phase != Phase.ARMED and phase != Phase.BUILDUP:
		return
	var slipper := _gap.find_slipper()
	if slipper:
		strike_now(slipper)
		return
	if _leaner == null:
		_wait_for_visitor(delta)
	elif not _holds(_leaner):
		_let_go()
	else:
		_steer(delta)
		_pause -= delta
		if phase == Phase.ARMED and _pause <= 0.0:
			buildup_time = NEXT_BUILDUP
			trigger(_leaner)


# --- Opbouw ---

func _wait_for_visitor(delta: float) -> void:
	_spot = WindowGap.nearest_spot(get_tree(), _frame.origin)
	var visitor := _spot.user() if _spot else null
	if phase != Phase.ARMED or visitor == null or visitor.is_seated or visitor.look.is_busy():
		_calm = settle_time
		return
	_calm -= delta
	if _calm > 0.0 or not visitor.take_control(self, 10):
		return
	# Het dagritme liet de plek los; houd hem bezet zolang hij hier hangt.
	_spot.claim(visitor)
	visitor.act(CharacterLook.Action.IDLE)
	_leaner = visitor
	_yaw = visitor.global_rotation.y
	buildup_time = FIRST_BUILDUP
	trigger(visitor)


func _on_buildup(victim: Node3D) -> void:
	if victim != _leaner:
		return
	_turn(true)
	_begin_script()
	_script.tween_interval(TURN_TIME)
	_script.tween_callback(_play_clip.bind(WindowClips.LEAN, 0.15))
	_script.tween_interval(WindowClips.LEAN_TOUCH)
	_script.tween_callback(_touch)
	_script.tween_interval(0.35)
	_script.tween_callback(_creak)
	_script.tween_interval(0.35)
	_script.tween_callback(_pane.drop_note)


func _touch() -> void:
	_is_leaning = true
	_pane.rattle(0.8, 0.25)
	_play(CREAK, -12.0, 1.5)


func _creak() -> void:
	_play(CREAK, 0.0, 1.0 if _near_misses_left > 0 else 0.8)
	_pane.tremble = 1.0
	_pane.sag_to(0.16 if _near_misses_left > 0 else 0.35, 1.0)
	_dust.restart()
	_draft.strength = 0.35


func _on_near_miss(victim: Node3D) -> void:
	if victim != _leaner:
		return
	_is_leaning = false
	_pause = NEAR_MISS_TIME
	get_tree().call_group("camera_rig", "watch", global_position, NEAR_MISS_TIME)
	get_tree().call_group("room_view", "reveal", global_position, NEAR_MISS_TIME)
	_pane.tremble = 0.0
	_pane.sag_to(1.0, 0.16, true)
	_play(CREAK, 2.0, 1.7)
	Sfx.play(self, &"clang", _middle(), -4.0, 0.7)
	Sfx.play(self, &"exclaim", _middle(), -8.0)
	_dust.restart()
	_draft.strength = 0.6
	_play_clip(WindowClips.STUMBLE, 0.05)
	_begin_script()
	_script.tween_interval(WindowClips.STUMBLE_TIME)
	_script.tween_callback(_turn.bind(false))
	_script.tween_interval(TURN_TIME * 0.7)
	_script.tween_callback(_play_clip.bind(WindowClips.MEND, 0.15))
	_script.tween_interval(WindowClips.MEND_GRAB + 0.15)
	_script.tween_callback(_mend)
	_script.tween_interval(WindowClips.MEND_KNOCK - WindowClips.MEND_GRAB - 0.15)
	_script.tween_callback(func() -> void:
		_play(KNOCK, 0.0, 1.0)
		_pane.rattle(0.7, 0.4))


func _mend() -> void:
	_play(CREAK, -4.0, 1.3)
	_pane.sag_to(0.0, WindowClips.MEND_FIXED - WindowClips.MEND_GRAB - 0.15, true)
	_draft.strength = 0.15


func _on_strike(victims: Array[Node3D]) -> void:
	_stop_script()
	var victim := victims[0] as Person if not victims.is_empty() else null
	var leans := victim != null and victim == _leaner and _is_leaning
	if victim != _leaner:
		_let_go() # hij stond er alleen maar naast
	_leaner = null
	_pane.fall_out()
	_draft.strength = 1.0
	_draft.tear_blinds()
	_gap.open()
	_dust.restart()
	$Splinters.restart()
	Sfx.play(self, &"break", _middle(), 0.0, 0.8)
	Sfx.play(self, &"slam", _middle(), 0.0)
	_play(CREAK, 0.0, 2.0)
	if victim:
		victim.take_control(self, 10)
		WindowFall.start(self, victim, _frame, leans, true)


func _in_reach(victim: Node3D) -> bool:
	return victim == _leaner and _holds(_leaner)


# --- Wie er leunt ---

func _holds(person: Person) -> bool:
	return is_instance_valid(person) and not person.health.is_dead \
			and person.controller == self and not person.is_slipping()


## Schuifelt naar de goede plek en draait. Dat doet niets anders zolang wij hem besturen.
func _steer(delta: float) -> void:
	var goal := _frame * Vector3(0.0, 0.0, STAND)
	goal.y = _leaner.global_position.y
	_leaner.global_position = _leaner.global_position.move_toward(goal, SHUFFLE_SPEED * delta)
	_leaner.global_rotation.y = rotate_toward(_leaner.global_rotation.y, _yaw, PI / TURN_TIME * delta)


## Met zijn rug naar het raam, of juist ernaartoe.
func _turn(away: bool) -> void:
	_yaw = _frame.basis.get_euler().y + (PI if away else 0.0)


func _play_clip(clip: StringName, blend: float) -> void:
	WindowClips.play(_leaner.look, clip, blend)


## Hij wordt weggeroepen, of het raam is hersteld.
func _let_go() -> void:
	_stop_script()
	_is_leaning = false
	_calm = settle_time
	_draft.strength = 0.0
	_pane.tremble = 0.0
	_pane.sag_to(0.0, 0.4)
	if not is_instance_valid(_leaner):
		_leaner = null
		return
	var person := _leaner
	_leaner = null
	if not person.health.is_dead and not person.is_slipping():
		WindowClips.finish(person.look)
	if is_instance_valid(_spot):
		_spot.release(person)
	person.release_control(self)


# --- Hulpjes ---

func _middle() -> Vector3:
	return _frame * Vector3(0.0, 1.4, 0.1)


func _begin_script() -> void:
	_stop_script()
	_script = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _stop_script() -> void:
	if _script:
		_script.kill()
	_script = null


func _play(stream: AudioStream, volume_db: float, pitch: float) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch * randf_range(0.95, 1.05)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.global_position = _middle()
	speaker.play()
