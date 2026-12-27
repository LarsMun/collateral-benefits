class_name CopierClips
extends RefCounted
## Bewegingen voor het kopieerongeval, in dezelfde notatie als OfficeClips.

const LIBRARY := &"copier"
## Vast met zijn das of mouw: hangen, losschieten, en dan het apparaat twee tikken geven.
const TUG := &"tug"
## Rechtop spartelen. Het ongeval houdt hem ondersteboven.
const KICK := &"kick"
## Plat tegen de glasplaat, voor de afdruk.
const PRESSED := &"pressed"

## Tijdstippen waarop beeld en geluid moeten aansluiten.
const PULLS: Array[float] = [0.3, 0.7, 1.1]
const FREE := 1.35
const SLAPS: Array[float] = [2.2, 2.55]
const TUG_TIME := 3.0

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		result.add_animation(TUG, OfficeClips._bake(rig, model, {"room": true, "length": TUG_TIME, "keys": _tug()}))
		result.add_animation(KICK, OfficeClips._bake(rig, model,
				{"room": true, "loops": true, "length": 0.8, "keys": _kick()}))
		result.add_animation(PRESSED, OfficeClips._bake(rig, model, {"room": true, "length": 0.1, "keys": [[0.0, _pressed()]]}))
		_libraries[model] = result
	return _libraries[model]


## Speelt een beweging over de gewone animatie heen.
static func play(look: CharacterLook, clip: StringName, blend: float) -> void:
	var player := _player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.speed_scale = 1.0
	player.play("%s/%s" % [LIBRARY, clip], blend)


## Terug naar wat hij aan het doen was, tenzij iets anders het al overnam.
static func finish(look: CharacterLook) -> void:
	var player := _player_of(look)
	if player.current_animation.begins_with(LIBRARY) or player.current_animation == "":
		player.play(CharacterLook.CLIPS[look.action], 0.25)


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


static func _tug() -> Array:
	var start: Dictionary = OfficeClips.STANDING
	# Beide handen om wat er vastzit, hakken in de vloer.
	var caught := {
		"hips": Vector3(0, 0.84, -0.10), "lean": Vector3(-22, 0, 0), "spine": Vector3(-10, 0, 0), "head": Vector3(18, 0, 0),
		"foot_l": Vector3(-0.17, 0.022, -0.16), "foot_r": Vector3(0.17, 0.022, 0.16),
		"hand_l": Vector3(-0.05, 1.18, -0.62), "hand_r": Vector3(0.05, 1.22, -0.72),
		"elbow_l": Vector3(-1, -0.4, 0), "elbow_r": Vector3(1, -0.4, 0),
		"fingers_l": Vector3(0.2, 0, -1), "fingers_r": Vector3(-0.2, 0, -1),
		"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0), "curl_l": 0.8, "curl_r": 0.8,
	}
	var heave := {
		"hips": Vector3(0, 0.72, 0.34), "lean": Vector3(34, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(10, 0, 0),
		"foot_l": Vector3(-0.2, 0.03, -0.30), "foot_r": Vector3(0.2, 0.03, -0.22),
		"toe_l": Vector3(18, 8, 0), "toe_r": Vector3(18, -8, 0),
		"hand_l": Vector3(-0.05, 1.05, -0.16), "hand_r": Vector3(0.05, 1.10, -0.26),
	}
	var keys: Array = [[0.0, start], [0.12, caught]]
	for pull in PULLS:
		keys.append([pull - 0.05, caught])
		keys.append([pull + 0.13, heave])
	keys.append_array([
		[FREE, heave],
		# Los: met zwaaiende armen naar achteren.
		[FREE + 0.14, {
			"hips": Vector3(0, 0.80, 0.42), "lean": Vector3(26, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-6, 0, 0),
			"foot_l": Vector3(-0.2, 0.32, -0.06), "foot_r": Vector3(0.18, 0.022, 0.46),
			"hand_l": Vector3(-0.62, 1.62, 0.2), "hand_r": Vector3(0.62, 1.55, 0.2),
			"fingers_l": Vector3(-1, 0.5, 0), "fingers_r": Vector3(1, 0.5, 0),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0}],
		[FREE + 0.4, start.merged({"hips": Vector3(0, 0.86, 0.18), "head": Vector3(-10, 0, 0),
			"hand_l": Vector3(-0.32, 0.95, 0.12), "hand_r": Vector3(0.32, 0.95, 0.12)}, true)],
		# Uithalen.
		[SLAPS[0] - 0.22, {
			"hips": Vector3(0, 0.87, -0.12), "lean": Vector3(10, 0, 0), "spine": Vector3(6, -18, 0), "head": Vector3(-8, 0, 0),
			"foot_l": Vector3(-0.14, 0.022, -0.36), "foot_r": Vector3(0.15, 0.022, 0.1),
			"hand_r": Vector3(0.32, 1.95, 0.05), "elbow_r": Vector3(1, 0, 0.4),
			"fingers_r": Vector3(0, 1, 0.3), "palm_r": Vector3(0, 0.2, -1)}],
	])
	for slap in SLAPS:
		keys.append([slap, {
			"hips": Vector3(0, 0.84, -0.26), "lean": Vector3(-20, 0, 0), "spine": Vector3(-12, 10, 0),
			"hand_r": Vector3(0.12, 1.12, -0.86), "fingers_r": Vector3(0, -0.1, -1), "palm_r": Vector3(0, -1, 0)}])
		keys.append([slap + 0.16, {"lean": Vector3(4, 0, 0), "spine": Vector3(4, -14, 0),
			"hand_r": Vector3(0.30, 1.85, -0.1), "fingers_r": Vector3(0, 1, -0.2), "palm_r": Vector3(0, 0, -1)}])
	keys.append([TUG_TIME, start])
	return keys


static func _kick() -> Array:
	var keys: Array = []
	for i in 9:
		var angle := TAU * i / 4.0
		var beat := 1.0 if i % 2 == 0 else -1.0
		var key := {
			"hips": Vector3(0, 0.90, 0.02), "lean": Vector3(0, 0, 5.0 * beat), "spine": Vector3(-6, 0, 0), "head": Vector3.ZERO,
			# Fietsen in de lucht, met af en toe een spagaat.
			"foot_l": Vector3(-0.17 - 0.14 * absf(sin(angle * 0.5)), 0.14 + 0.14 * cos(angle), -0.04 + 0.42 * sin(angle)),
			"foot_r": Vector3(0.17 + 0.14 * absf(sin(angle * 0.5)), 0.14 - 0.14 * cos(angle), -0.04 - 0.42 * sin(angle)),
			"knee_l": Vector3(-0.5, 0, -1), "knee_r": Vector3(0.5, 0, -1),
			"toe_l": Vector3(-20.0 + 30.0 * beat, 10, 0), "toe_r": Vector3(-20.0 - 30.0 * beat, -10, 0),
			"hand_l": Vector3(-0.2, 1.75, -0.1), "hand_r": Vector3(0.2, 1.75, -0.1),
			"elbow_l": Vector3(-1, 0, 0), "elbow_r": Vector3(1, 0, 0),
			"fingers_l": Vector3(0, 1, 0), "fingers_r": Vector3(0, 1, 0),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0,
			"arm_l": 1.0, "arm_r": 1.0,
		}
		keys.append([i * 0.1, key])
	return keys


static func _pressed() -> Dictionary:
	return OfficeClips.STANDING.merged({
		"foot_l": Vector3(-0.30, 0.05, 0.02), "foot_r": Vector3(0.24, 0.08, 0.02), "hips": Vector3(0, 0.84, 0.03),
		"knee_l": Vector3(-1, 0, -0.3), "knee_r": Vector3(1, 0, -0.3),
		"toe_l": Vector3(-60, 40, 0), "toe_r": Vector3(-60, -40, 0),
		"spine": Vector3(0, 0, 4), "head": Vector3(4, 0, -12),
		"hand_l": Vector3(-0.32, 1.66, -0.12), "hand_r": Vector3(0.34, 1.74, -0.12),
		"elbow_l": Vector3(-1, -0.6, 0), "elbow_r": Vector3(1, -0.6, 0),
		"fingers_l": Vector3(-0.15, 1, 0), "fingers_r": Vector3(0.15, 1, 0),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0,
	}, true)
