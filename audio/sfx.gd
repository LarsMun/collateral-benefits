class_name Sfx
extends RefCounted
## Plays sounds. Replace one? Put another file with the same name in audio/.

const SOUNDS: Dictionary[StringName, AudioStreamWAV] = {
	&"alarm": preload("res://audio/alarm.wav"),
	&"break": preload("res://audio/break.wav"),
	&"button": preload("res://audio/button.wav"),
	&"door": preload("res://audio/door.wav"),
	&"exclaim": preload("res://audio/exclaim.wav"),
	&"impact": preload("res://audio/impact.wav"),
	&"pickup": preload("res://audio/pickup.wav"),
	&"question": preload("res://audio/question.wav"),
	&"rise": preload("res://audio/rise.wav"),
	&"shot": preload("res://audio/shot.wav"),
	&"slam": preload("res://audio/slam.wav"),
	&"squish": preload("res://audio/squish.wav"),
	&"stamp": preload("res://audio/stamp.wav"),
	&"step": preload("res://audio/step.wav"),
	&"clang": preload("res://audio/clang.wav"),
	&"scream": preload("res://audio/scream.wav"),
	&"hack": preload("res://audio/hack.wav"),
	&"denied": preload("res://audio/denied.wav"),
	&"slurp": preload("res://audio/slurp.wav"),
	&"rattle": preload("res://audio/rattle.wav"),
	&"grind": preload("res://audio/grind.wav"),
}


## Sound at a place in the level. Slightly different pitch every time,
## so that repetition is not noticeable.
static func play(from: Node, sound: StringName, at: Vector3,
		volume_db: float = 0.0, pitch: float = 1.0) -> void:
	play_stream(from, SOUNDS[sound], at, volume_db, pitch)


## The same for a sound that is not in SOUNDS.
static func play_stream(from: Node, stream: AudioStream, at: Vector3,
		volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch * randf_range(0.94, 1.06)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.position = at
	speaker.finished.connect(speaker.queue_free)
	speaker.autoplay = true
	from.get_tree().current_scene.add_child(speaker)


## Sound without a place, for the screen itself.
static func play_ui(from: Node, sound: StringName, volume_db: float = 0.0) -> void:
	var speaker := _flat_speaker(sound, volume_db)
	speaker.finished.connect(speaker.queue_free)
	from.add_child(speaker)


## Sound that keeps playing until you stop the returned player.
static func loop(from: Node, sound: StringName, volume_db: float = 0.0) -> AudioStreamPlayer:
	var stream := SOUNDS[sound]
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var speaker := _flat_speaker(sound, volume_db)
	from.add_child(speaker)
	return speaker


static func _flat_speaker(sound: StringName, volume_db: float) -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = SOUNDS[sound]
	speaker.volume_db = volume_db
	speaker.autoplay = true
	return speaker
