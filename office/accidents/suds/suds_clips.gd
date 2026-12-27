class_name SudsClips
extends RefCounted
## Bewegingen voor het zeepsop, in dezelfde notatie als OfficeClips. Ze gaan over
## de gewone animatie van CharacterLook heen.

const LIBRARY := &"suds"
## Lopen met één hand achter zich aan de mopsteel.
const PULL := &"pull"
const MOP := &"mop"
## Na het opstaan: vuist naar de vloer.
const FIST := &"fist"
const FIST_TIME := 1.5

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


## Rekent de bewegingen alvast uit, zodat het beeld niet hapert.
static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		result.add_animation(PULL, OfficeClips._bake(rig, model,
				{"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, _holding()]]}))
		result.add_animation(MOP, OfficeClips._bake(rig, model,
				{"room": true, "loops": true, "length": 1.6, "keys": _mopping()}))
		result.add_animation(FIST, OfficeClips._bake(rig, model,
				{"base": "Idle_Neutral", "length": FIST_TIME, "keys": _shaking()}))
		_libraries[model] = result
	return _libraries[model]


static func play(look: CharacterLook, clip: StringName, blend: float = 0.2) -> void:
	var player := _player_of(look)
	if player.current_animation == _path(clip):
		return
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.play(_path(clip), blend)


## Terug naar wat hij aan het doen was, tenzij iets anders het al overnam.
static func finish(look: CharacterLook, clip: StringName) -> void:
	var player := _player_of(look)
	if player.current_animation == _path(clip):
		player.play(CharacterLook.CLIPS[look.action], 0.2)


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


static func _holding() -> Dictionary:
	return {
		"hand_r": Vector3(0.34, 1.04, 0.24), "elbow_r": Vector3(1, 0.2, 0.3),
		"fingers_r": Vector3(-0.2, -0.5, 1), "palm_r": Vector3(-1, 0, 0), "curl_r": 0.8, "arm_r": 1.0,
		"spine": Vector3(-7, -8, 0),
	}


static func _mopping() -> Array:
	var left := OfficeClips.STANDING.merged({
		"hips": Vector3(-0.02, 0.85, 0.06), "lean": Vector3(-12, 0, 0), "spine": Vector3(-14, 14, 0), "head": Vector3(-10, 10, 0),
		"foot_l": Vector3(-0.17, 0.022, -0.12), "foot_r": Vector3(0.17, 0.022, 0.14),
		"hand_r": Vector3(0.10, 1.20, -0.30), "elbow_r": Vector3(1, -0.4, 0.3),
		"hand_l": Vector3(-0.10, 0.90, -0.46), "elbow_l": Vector3(-1, -0.3, 0.4),
		"fingers_r": Vector3(-1, 0, -0.4), "palm_r": Vector3(0, -0.4, -1), "curl_r": 0.8,
		"fingers_l": Vector3(1, 0, -0.4), "palm_l": Vector3(0, -0.4, -1), "curl_l": 0.8,
	}, true)
	return [
		[0.0, left],
		[0.7, {"hips": Vector3(0.03, 0.85, 0.06), "spine": Vector3(-14, -16, 0), "head": Vector3(-10, -12, 0),
			"hand_r": Vector3(0.03, 1.20, -0.30), "hand_l": Vector3(0.09, 0.90, -0.46)}],
		[0.8, {}],
		[1.5, left],
		[1.6, left],
	]


static func _shaking() -> Array:
	var calm := {
		"arm_r": 0.0, "curl_r": 0.3, "spine": Vector3.ZERO, "head": Vector3.ZERO,
		"hand_r": Vector3(0.3, 1.3, -0.3), "elbow_r": Vector3(1, -0.6, 0.2),
		"fingers_r": Vector3(-0.2, 1, -0.2), "palm_r": Vector3(-1, 0, 0.2),
	}
	var keys: Array = [[0.0, calm], [0.25, {"arm_r": 1.0, "curl_r": 1.0, "hand_r": Vector3(0.28, 1.62, -0.28),
			"spine": Vector3(-8, 8, 0), "head": Vector3(-16, 0, 0)}]]
	for i in 4:
		keys.append([0.37 + i * 0.22, {"hand_r": Vector3(0.24, 1.47, -0.42), "head": Vector3(-20, 8, 0)}])
		keys.append([0.48 + i * 0.22, {"hand_r": Vector3(0.29, 1.64, -0.26), "head": Vector3(-14, -6, 0)}])
	keys.append([FIST_TIME, calm])
	return keys
