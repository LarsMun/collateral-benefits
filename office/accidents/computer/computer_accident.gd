class_name ComputerAccident
extends Accident
## Cable open, keyboard under current. Whoever sits down to type gets the shock.
## Put this scene as a child of a Workstation. If there is a puddle by the desk,
## everyone standing in it gets it too.

## His head on the keyboard. The same in every language.
const BONK_TEXT := "jjjjjjjjjjjjjjjjjj"

const REACH := 0.9
const DESK_HEIGHT := 0.74
const LAMP_REACH := 4.5
## Spots on the computer, with the desktop at height 0.
const KEYBOARD := Vector3(0.0, 0.03, 0.16)
const SCREEN := Vector3(0.0, 0.3, -0.1)
const PLUG := Vector3(0.427, 0.02, -0.265)
const CABLE: Array[Vector3] = [PLUG, Vector3(0.38, 0.02, -0.15), Vector3(0.35, 0.03, -0.05),
	Vector3(0.43, 0.02, -0.03), Vector3(0.43, 0.02, -0.17), Vector3(0.28, 0.02, -0.27)]

const CRACKLE := preload("res://office/accidents/computer/crackle.wav")
const ZAP := preload("res://office/accidents/computer/zap.wav")

## Empty: the Computer of the workstation this accident is in.
@export var computer: Node3D
## This long someone has to sit calmly before it begins.
@export var settle_time: float = 1.0

## Off: the workstation is disconnected, see PatchPanel. Then nothing can go wrong.
var is_powered: bool = true:
	set(value):
		is_powered = value
		if _screen != null:
			_screen.visible = value
		if not value:
			_popup.dismiss()

var _calm: float = 0.0
var _next_spark: float = 0.0
var _buildup: float = 0.0
var _warning: int = 0
var _is_live: bool = false
var _is_flickering: bool = false
var _lamps: Dictionary[Light3D, float] = {}
var _screen: MeshInstance3D
var _screen_material: StandardMaterial3D
var _screen_text := Label3D.new()
var _monitor_tween: Tween

@onready var _desk: Reactive = $Desk
@onready var _seat_area: Area3D = $SeatArea
@onready var _popup: AiPopup = $Popup
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	if computer == null:
		computer = get_parent().get_node_or_null("Computer")
	if computer == null:
		push_error("ComputerAccident has no computer: put it in a Workstation.")
		set_process(false)
		set_physics_process(false)
		return
	_calm = settle_time
	ShockClips.library(&"men")
	ShockClips.library(&"women")
	_prepare_screen()
	Events.person_died.connect(_on_person_died)
	# The workstation only moves its computer into place once we are already done.
	_align.call_deferred()


func _physics_process(delta: float) -> void:
	if phase != Phase.ARMED:
		return
	var typist := _find_typist() if is_powered else null
	if typist == null:
		_calm = settle_time
		return
	_calm -= delta
	if _calm <= 0.0:
		trigger(typist)


func _process(delta: float) -> void:
	if _is_live:
		_light.light_energy = randf_range(2.5, 7.0)
		_set_lamps(randf_range(0.25, 0.7))
		_set_screen(randf_range(0.5, 3.0))
		return
	if phase == Phase.BUILDUP:
		_buildup = minf(_buildup + delta / buildup_time, 1.0)
		_set_screen(randf_range(0.15, 2.2))
		_set_lamps(randf_range(0.35, 0.8) if _buildup > 0.35 else 1.0)
	elif _is_flickering:
		_calm_down()
	_next_spark -= delta
	if _next_spark > 0.0:
		return
	if phase == Phase.BUILDUP:
		_next_spark = lerpf(0.2, 0.06, _buildup)
		_spark_along_cable()
	elif phase == Phase.ARMED and is_powered:
		# A spark now and then: the player sees that the cable is exposed.
		_next_spark = randf_range(1.2, 2.6)
		SparkArc.burst(self, _at(PLUG), _at(PLUG + _random(0.09)), 0.016)
		_play(CRACKLE, _at(PLUG), -20.0)


## Someone has just plugged himself back in. If the cable is exposed, that crackles.
func greet() -> void:
	_play(preload("res://audio/button.wav"), _at(PLUG), 0.0)
	_say(Texts.pick("COMPUTER_BACK"), 1.6)
	if phase == Phase.ARMED:
		_burst(_at(PLUG), 4, 0.16)
		_play(CRACKLE, _at(PLUG), -6.0)


## Is someone sitting here, or just sitting down?
func is_occupied() -> bool:
	return get_tree().get_nodes_in_group("people").any(func(body: Node) -> bool:
		return body is Person and _is_alive(body) and (body.is_seated or body.is_changing_seat()) \
				and _distance(body) <= REACH)


# --- Course of the accident ---

func _on_buildup(_victim: Node3D) -> void:
	_buildup = 0.0
	_next_spark = 0.0
	_is_flickering = true
	_find_lamps()
	var warnings := Texts.all("COMPUTER_WARNING")
	_say(warnings[_warning % warnings.size()], buildup_time + 0.6)
	_warning += 1


func _on_near_miss(victim: Node3D) -> void:
	_calm = ShockClips.FLINCH_TIME + settle_time + 0.6
	_calm_down()
	_burst(_at(KEYBOARD), 7, 0.3)
	Flash.burst(self, _at(KEYBOARD), SparkArc.COLOR, 6.0, 3.0)
	_play(CRACKLE, _at(KEYBOARD), 2.0)
	_say(Texts.one("COMPUTER_NEAR_MISS"), 2.6)
	var person := victim as Person
	if person == null:
		return
	ShockClips.play(person.look, ShockClips.FLINCH, 0.04)
	Sfx.play(self, &"exclaim", person.global_position + Vector3.UP * 1.3, -8.0)
	var tween := create_tween()
	for tap in ShockClips.FLINCH_TAPS:
		tween.parallel().tween_callback(_tap_monitor.bind(person)).set_delay(tap)
	tween.parallel().tween_callback(func() -> void:
		if is_instance_valid(person):
			ShockClips.finish(person.look, ShockClips.FLINCH)).set_delay(ShockClips.FLINCH_TIME)


func _on_strike(victims: Array[Node3D]) -> void:
	_find_lamps()
	_is_live = true
	computer.add_to_group("broken")
	_light.visible = true
	# From here on every puddle at the desk is under current too.
	_desk.add_trait(Traits.Type.POWERED)
	_say(Texts.one("COMPUTER_STRIKE"), ShockClips.POP)
	_play(ZAP, _at(KEYBOARD), 3.0)
	Flash.burst(self, _at(KEYBOARD), SparkArc.COLOR, 14.0, 6.0)

	var tween := create_tween()
	for victim in victims:
		if victim is Person:
			victim.take_control(self, 10)
			_electrocute.call_deferred(victim, ShockClips.SEATED, ShockClips.POP)
	tween.tween_interval(ShockClips.POP)
	tween.tween_callback(_pop_screen)
	tween.tween_interval(ShockClips.BONK - ShockClips.POP)
	tween.tween_callback(_bonk)
	tween.tween_interval(ShockClips.TWITCH - ShockClips.BONK)
	tween.tween_callback(_say.bind(Texts.one("COMPUTER_SENT"), 2.8))
	tween.tween_callback(Sfx.play.bind(self, &"button", _at(KEYBOARD), -4.0))


func _in_reach(victim: Node3D) -> bool:
	return is_powered and victim is Person and victim.is_seated and _distance(victim) <= REACH


# --- Victims ---

func _find_typist() -> Person:
	var best := _nearest_seated(get_tree().get_nodes_in_group("staff"))
	return best if best else _nearest_seated(_seat_area.get_overlapping_bodies())


func _nearest_seated(candidates: Array) -> Person:
	var best: Person = null
	for body: Node in candidates:
		if body is Person and _is_alive(body) and _in_reach(body) \
				and (best == null or _distance(body) < _distance(best)):
			best = body
	return best


func _distance(body: Node3D) -> float:
	var offset := body.global_position - _at(KEYBOARD)
	return Vector2(offset.x, offset.z).length()


## Call after death: Person is then already playing DEAD, this goes on top of it.
func _electrocute(person: Person, clip: StringName, seconds: float) -> void:
	if not is_instance_valid(person):
		return
	var from := _at(KEYBOARD) if clip == ShockClips.SEATED else person.global_position
	var effect := ElectrocutedLook.start(self, person.look, from)
	if clip != &"":
		ShockClips.play(person.look, clip, 0.03)
	var tween := effect.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(effect.burn_out)
	if clip == ShockClips.STANDING:
		tween.tween_callback(func() -> void: ShockClips.finish(person.look, clip))


## Someone else was standing in the puddle that just came under current.
func _on_person_died(person: Person, death_cause: StringName) -> void:
	if not _is_live or death_cause != Spill.CAUSE or _distance(person) > 6.0:
		return
	var stands := not person.is_seated and not person.is_slipping()
	_electrocute(person, ShockClips.STANDING if stands else &"", ShockClips.STANDING_TIME - 0.05)


# --- Blow ---

func _pop_screen() -> void:
	_is_live = false
	_light.visible = false
	_desk.remove_trait(Traits.Type.POWERED)
	_popup.dismiss()
	_set_screen(0.0)
	_screen_text.text = ""
	_play(preload("res://audio/break.wav"), _at(SCREEN), 2.0)
	Sfx.play(self, &"shot", _at(SCREEN), -4.0, 0.7)
	Flash.burst(self, _at(SCREEN), SparkArc.COLOR, 18.0, 7.0)
	_burst(_at(SCREEN), 9, 0.7)
	$Shards.global_position = _at(SCREEN)
	$Shards.restart()
	_nudge_monitor(9.0, 0.08)
	var smoke := SmokePuffs.make(12, 0.42, 2.8)
	smoke.position = SCREEN + Vector3(0, DESK_HEIGHT + 0.12, -0.05)
	add_child(smoke)

	# Dark for a moment, then the light jumps on and he is sitting there.
	_set_lamps(0.06)
	var tween := create_tween()
	for step: Array in [[0.28, 0.7], [0.06, 0.15], [0.07, 1.0]]:
		tween.tween_interval(step[0])
		tween.tween_callback(_set_lamps.bind(step[1]))


func _bonk() -> void:
	Sfx.play(self, &"impact", _at(KEYBOARD), 2.0)
	Sfx.play(self, &"squish", _at(KEYBOARD), -12.0)
	$Keys.global_position = _at(KEYBOARD)
	$Keys.restart()
	_nudge_monitor(6.0, 0.05)
	_set_screen(1.1)
	_say(BONK_TEXT, 1.2)
	# A little blood on the desk, which drips off the edge a bit later.
	var desk := Vector3(0, DESK_HEIGHT, 0)
	Gore.pool(self, desk + Vector3(-0.03, 0.0, 0.2), 0.15, 0)
	Gore.pool(self, desk + Vector3(-0.29, 0.0, 0.24), 0.03, 0)
	Gore.pool(self, desk + Vector3(0.27, 0.0, 0.3), 0.022, 0)
	var tween := create_tween()
	tween.tween_interval(1.1)
	tween.tween_callback(Gore.pool.bind(self, Vector3(0.3, 0.0, 0.52), 0.12, 6))


# --- Computer ---

func _prepare_screen() -> void:
	_screen = computer.get_node("Screen")
	_screen_material = _screen.get_active_material(0).duplicate()
	_screen_material.emission_texture = null
	_screen_material.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	_screen_material.emission = Color(0.05, 0.42, 0.4)
	# The screen itself shows the same text, for whoever zooms in.
	_screen_text.font_size = 48
	_screen_text.pixel_size = 0.0009
	_screen_text.width = 420.0
	_screen_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_text.outline_size = 0
	_screen_text.modulate = AiPopup.TEXT_COLOR
	_screen_text.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Vector3(0, 0.297, -0.095))
	_screen_text.visible = false
	_screen.add_child(_screen_text)


func _set_screen(energy: float) -> void:
	_is_flickering = true
	_screen.set_surface_override_material(0, _screen_material)
	_screen_material.emission_energy_multiplier = energy
	_screen_text.visible = energy > 0.0


## Back to the normal picture: it just went right, or someone repaired it.
func _calm_down() -> void:
	if phase == Phase.STRIKE or phase == Phase.DONE:
		return
	_is_flickering = false
	_screen.set_surface_override_material(0, null)
	_screen_text.visible = false
	_set_lamps(1.0)
	if phase == Phase.IDLE:
		_popup.dismiss()


func _say(text: String, seconds: float) -> void:
	_screen_text.text = text
	_popup.say(text, seconds)
	Sfx.play(self, &"hack", _at(SCREEN), -16.0)


func _tap_monitor(person: Person) -> void:
	# If he has run away in the meantime, nobody types.
	if is_instance_valid(person) and _is_alive(person) and _in_reach(person):
		_nudge_monitor(4.0, 0.06)
		Sfx.play(self, &"button", _at(SCREEN), 0.0, 0.6)


func _nudge_monitor(degrees: float, time: float) -> void:
	if _monitor_tween:
		_monitor_tween.kill()
	_monitor_tween = create_tween()
	for angle: float in [-degrees, degrees * 0.4, 0.0]:
		for part: Node3D in [computer.get_node("Monitor"), _screen]:
			_monitor_tween.parallel().tween_property(part, "rotation:x", deg_to_rad(angle), time)
		_monitor_tween.chain()


# --- Sparks, light and sound ---

func _spark_along_cable() -> void:
	var from := CABLE[randi() % CABLE.size()]
	SparkArc.burst(self, _at(from), _at(from + _random(0.16)), lerpf(0.018, 0.028, _buildup))
	if _buildup > 0.45:
		# The current finds the keyboard.
		SparkArc.burst(self, _at(CABLE[2]), _at(KEYBOARD + Vector3(randf_range(0.0, 0.2), 0, 0)), 0.026)
	Flash.burst(self, _at(from), SparkArc.COLOR, 1.5, 1.6)
	_play(CRACKLE, _at(from), lerpf(-14.0, -4.0, _buildup))


func _burst(at: Vector3, count: int, size: float) -> void:
	for i in count:
		SparkArc.burst(self, at, at + _random(size), 0.03, 0.14)


func _random(size: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized() * size


func _find_lamps() -> void:
	if not _lamps.is_empty():
		return
	for lamp: Light3D in get_tree().current_scene.find_children("*", "Light3D", true, false):
		if lamp is not DirectionalLight3D and lamp is not Flash and lamp.owner != self \
				and lamp.global_position.distance_to(_at(SCREEN)) < LAMP_REACH:
			_lamps[lamp] = lamp.light_energy


func _set_lamps(level: float) -> void:
	for lamp: Variant in _lamps:
		if is_instance_valid(lamp):
			lamp.light_energy = _lamps[lamp] * level
	if level == 1.0:
		_lamps.clear()


func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = randf_range(0.9, 1.12)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.global_position = at
	speaker.play()


func _at(point: Vector3) -> Vector3:
	return computer.global_transform * point


func _align() -> void:
	global_transform = computer.global_transform.translated_local(Vector3.DOWN * DESK_HEIGHT)
