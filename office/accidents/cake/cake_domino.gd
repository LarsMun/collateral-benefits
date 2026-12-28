class_name CakeDomino
extends Node3D
## Wat er na de tweede hap te zien is: ze gaan om de beurt om, steeds sneller en
## elk op een andere manier. De laatste kijkt nog even rond en pakt dan de taart.

## Alles ligt; de lichamen blijven liggen.
signal finished

const FIRST_GAP := 1.15
const GAP_SHRINK := 0.68
const FALLS: Array[StringName] = [CakeClips.PLANK, CakeClips.BALLOON, CakeClips.PIROUETTE, CakeClips.BOW]
## Van het midden van de taart tot de voeten van de laatste.
const FACE_DISTANCE := 0.67
const FROSTING := Color(0.62, 0.56, 0.44)

const INFLATE := preload("res://office/accidents/cake/inflate.wav")
const DEFLATE := preload("res://office/accidents/cake/deflate.wav")
const TOOT := preload("res://office/accidents/cake/toot.wav")

var is_done: bool = false
## Zo laat begint elk slachtoffer te vallen, in seconden na de klap.
var starts: Array[float] = []

var _cake: Node3D
var _cause: StringName
var _floor: float
var _time: float = 0.0
## Wat er nog moet gebeuren: [tijdstip, wat].
var _events: Array[Array] = []


func start(order: Array[Person], cake: Node3D, cause: StringName) -> void:
	# Los van de taart, zodat alles blijft liggen waar het valt.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_cake = cake
	_cause = cause
	_floor = order[0].global_position.y
	var at := 0.0
	var gap := FIRST_GAP
	for i in order.size():
		var person := order[i]
		person.stop()
		var is_last := i == order.size() - 1
		starts.append(at)
		CakeClips.play(person.look, CakeClips.QUEASY, 0.25, randf_range(0.85, 1.15))
		var fall: Callable = _fall_in_cake.bind(person) if is_last else _fall.bind(person, FALLS[i % FALLS.size()])
		# De eerste sterft door het ongeval zelf, direct hierna.
		if i == 0:
			fall.call_deferred()
		else:
			_later(at, fall)
		at += gap
		gap *= GAP_SHRINK
	Sfx.play(self, &"question", _cake.global_position, -4.0, 0.8)
	set_physics_process(true)


func play_sound(stream: AudioStream, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch * randf_range(0.95, 1.06)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.global_position = at
	speaker.play()


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time += delta
	get_tree().call_group("camera_rig", "watch", _cake.global_position + Vector3(0, 0, 1.2), 1.5)
	# Een gebeurtenis kan zelf nieuwe toevoegen.
	for event: Array in _events.duplicate():
		if event[0] <= _time:
			_events.erase(event)
			event[1].call()
	if _events.is_empty():
		set_physics_process(false)
		is_done = true
		finished.emit()


func _later(seconds: float, action: Callable) -> void:
	_events.append([_time + seconds, action])


# --- Vallen ---

## Onwaar als hij er niet meer is, of al door iets anders omkwam.
func _take(person: Variant, is_first: bool) -> bool:
	if not is_instance_valid(person):
		return false
	if person.health.is_dead:
		return is_first and person.health.last_cause == _cause
	person.health.take_damage(INF, _cause)
	return true


func _fall(person: Variant, clip: StringName) -> void:
	if not _take(person, _time == 0.0):
		return
	var away: Vector3 = person.global_position - _cake.global_position
	away.y = 0.0
	var forward := clip == CakeClips.BOW
	var direction := _free_direction(person.global_position, away.normalized(), 1.0 if forward else 1.8)
	var yaw := atan2(-direction.x, -direction.z) if forward else atan2(direction.x, direction.z)
	CakeClips.play(person.look, clip, 0.08)
	Sfx.play(self, &"exclaim", person.global_position + Vector3.UP * 1.5, -8.0, randf_range(0.8, 1.3))
	var tween: Tween = person.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(part: float) -> void:
		person.rotation.y = lerp_angle(person.rotation.y, yaw, part), 0.0, 1.0, 0.3)
	match clip:
		CakeClips.PLANK:
			_later(CakeClips.PLANK_HIT, _hit_floor.bind(person, "Head", 0.34))
		CakeClips.BALLOON:
			_inflate(person)
		CakeClips.PIROUETTE:
			_spin(person)
		CakeClips.BOW:
			_later(CakeClips.BOW_HIT, _hit_floor.bind(person, "Head", 0.16))


func _inflate(person: Person) -> void:
	var look := person.look
	play_sound(INFLATE, person.global_position + Vector3.UP, 0.0)
	# Een bal in de kleur van zijn kleding om zijn romp: hoofd, handen en voeten steken uit.
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.material_override = CharacterParts.material(look.appearance.color_of(&"top"))
	ball.position = Vector3(0, 1.03, 0.02)
	ball.scale = Vector3.ONE * 0.1
	look.add_child(ball)
	_later(CakeClips.BALLOON_POP, func() -> void:
		if is_instance_valid(ball):
			ball.queue_free())
	var tween := look.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# In drie pompslagen groter, en van de vloer.
	for i in 3:
		var size: float = [0.5, 0.68, 0.86][i]
		tween.tween_property(ball, "scale", Vector3(size, size * 0.9, size), 0.22) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(look, "position:y", 0.13 * (i + 1), 0.22)
		tween.tween_interval(0.07)
	var left := CakeClips.BALLOON_FLAT - CakeClips.BALLOON_POP
	tween.tween_interval(CakeClips.BALLOON_POP - 0.87)
	# Leeglopen: rondjes door de lucht, dan plat neer.
	tween.tween_method(func(part: float) -> void:
		var angle := part * TAU * 2.5
		var reach := 0.42 * sin(part * PI)
		look.position = Vector3(cos(angle) * reach, 0.4 + 0.75 * sin(part * PI) - 0.4 * part, sin(angle) * reach)
		look.rotation.y = -angle
		look.rotation.x = sin(part * 22.0) * 0.5, 0.0, 1.0, left - 0.05)
	tween.tween_property(look, "transform", Transform3D(Basis.from_scale(Vector3(1.12, 0.45, 1.08)), Vector3.UP * 0.05), 0.08)
	_later(CakeClips.BALLOON_POP, func() -> void:
		if not is_instance_valid(person):
			return
		var chest := person.global_position + Vector3.UP * 1.3
		Sfx.play(self, &"shot", chest, -6.0, 1.5)
		play_sound(DEFLATE, chest, 2.0)
		_burst($Confetti, chest)
		_shake(0.12))
	_later(CakeClips.BALLOON_FLAT + 0.03, _hit_floor.bind(person, "Hips", 0.22))


func _spin(person: Person) -> void:
	var look := person.look
	Sfx.play(self, &"rise", person.global_position, -8.0, 1.6)
	var tween := look.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(look, "rotation:y", TAU * 4.0, CakeClips.SPIN_TIME + 0.1) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(look, "rotation:y", 0.0, 0.0)
	_later(CakeClips.SPIN_HIT, _hit_floor.bind(person, "Hips", 0.2))


func _hit_floor(person: Variant, bone: String, blood: float) -> void:
	if not is_instance_valid(person):
		return
	var at: Vector3 = person.look.bone_position(bone)
	at.y = _floor
	Sfx.play(self, &"impact", at, 1.0)
	Sfx.play(self, &"squish", at, -8.0)
	_burst($Dust, at + Vector3.UP * 0.1)
	Gore.pool(self, at, blood, 5)
	_shake(0.14)


# --- De laatste ---

func _fall_in_cake(person: Variant) -> void:
	if not _take(person, _time == 0.0):
		_later(0.5, _celebrate)
		return
	CakeClips.play(person.look, CakeClips.FACEPLANT, 0.15)
	Speech.say(person, Texts.one("CAKE_ANY_COFFEE"), CakeClips.SPLAT - 0.35)
	var front := _cake.global_basis.orthonormalized().z
	var spot := _cake.global_position + front * FACE_DISTANCE
	spot.y = _floor
	var yaw := atan2(front.x, front.z)
	var tween: Tween = person.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(1.0)
	tween.tween_method(func(part: float) -> void:
		person.rotation.y = lerp_angle(person.rotation.y, yaw, part)
		person.global_position = person.global_position.lerp(spot, part), 0.0, 1.0, 0.6)
	_later(CakeClips.SPLAT, _splat)
	_later(CakeClips.SPLAT + 1.5, _celebrate)


func _splat() -> void:
	var top := _cake.global_position + Vector3.UP * 0.3
	var layers: Node3D = _cake.get_node("Cake")
	var candles: Node3D = _cake.get_node("Candles")
	Sfx.play(self, &"slam", top, 0.0, 0.8)
	Sfx.play(self, &"squish", top, 5.0, 0.7)
	_burst($Frosting, top)
	_burst($Crumbs, top)
	_shake(0.3)
	candles.visible = false
	layers.scale = Vector3(1.0, 1.0, 1.0)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(layers, "scale", Vector3(1.32, 0.42, 1.32), 0.06)
	tween.tween_property(layers, "scale", Vector3(1.25, 0.5, 1.25), 0.15)
	# Glazuur op tafel en op de vloer ervoor.
	var front := _cake.global_basis.orthonormalized().z
	Gore.pool(self, _cake.global_position, 0.36, 10, FROSTING)
	var ground := _cake.global_position + front * 1.35
	Gore.pool(self, Vector3(ground.x, _floor, ground.z), 0.1, 16, FROSTING)
	# De kaarsen vliegen eruit; eentje blijft in de vloer steken.
	for i in 6:
		_throw_candle(top, front.rotated(Vector3.UP, -1.1 + i * 0.45) * randf_range(0.9, 1.9))


func _throw_candle(from: Vector3, offset: Vector3) -> void:
	var candle: Node3D = $Candle.duplicate()
	candle.visible = true
	add_child(candle)
	candle.global_position = from
	var to := from + offset
	to.y = _floor + 0.02
	var end := Vector3(PI / 2.0, randf() * TAU, 0.0)
	var tween := candle.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(part: float) -> void:
		candle.global_position = from.lerp(to, part) + Vector3.UP * 1.0 * sin(part * PI)
		candle.rotation = end + Vector3(9.0, 0, 6.0) * (1.0 - part), 0.0, 1.0, randf_range(0.5, 0.75))


## Iemand had nog slingers besteld.
func _celebrate() -> void:
	var top := _cake.global_position + Vector3.UP * 1.1
	play_sound(TOOT, top, 0.0)
	_burst($Confetti, top)
	get_tree().call_group("treat_break", "close")


# --- Hulpjes ---

## Eerste richting waar een lichaam van `length` past, zo recht mogelijk van de
## taart af.
func _free_direction(from: Vector3, wanted: Vector3, length: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.5, length)
	for degrees: float in [0, 20, -20, 40, -40, 60, -60, 80, -80, 100, -100, 130, -130]:
		var direction := wanted.rotated(Vector3.UP, deg_to_rad(degrees))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = box
		query.collision_mask = 5 # muren en meubels
		query.transform = Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)),
				from + Vector3.UP * 0.5 + direction * length / 2.0)
		if space.intersect_shape(query, 1).is_empty():
			return direction
	return wanted


func _shake(amount: float) -> void:
	get_tree().call_group("camera_rig", "shake", amount)


## Laat een kopie van een deeltjesbron één keer afgaan.
func _burst(source: CPUParticles3D, at: Vector3) -> void:
	var copy: CPUParticles3D = source.duplicate()
	copy.position = at
	copy.finished.connect(copy.queue_free)
	add_child(copy)
	copy.emitting = true
