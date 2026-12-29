class_name ShockClips
extends RefCounted
## Movements for the computer accident, in the same notation as OfficeClips.
## Origin and dimensions as with CharacterLook.Action.TYPE.

const LIBRARY := &"shock"
## Startling, shaking out the hand, giving the monitor a tap, typing on.
const FLINCH := &"flinch"
## Twitching rigidly, collapsing, nothing for a moment, with the head on the keys.
const SEATED := &"seated"
## For whoever stands in the puddle. After that he falls over with the normal animation.
const STANDING := &"standing"

## Reaching seated for the plug behind the screen and pushing it in.
const PLUG_IN := &"plug_in"

## Moments where picture and sound have to line up.
const FLINCH_TAPS: Array[float] = [1.45, 1.75]
const FLINCH_TIME := 2.5
const POP := 1.3
const BONK := 2.6
const TWITCH := 4.0
const STANDING_TIME := 1.0
const PLUG_CLICK := 1.15
const PLUG_TIME := 1.8

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


## Computes the movements ahead, so the picture does not stutter.
static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		result.add_animation(FLINCH, OfficeClips._bake(rig, model, {"room": true, "length": 2.6, "keys": _flinch()}))
		result.add_animation(SEATED, OfficeClips._bake(rig, model, {"room": true, "length": 4.4, "keys": _seated()}))
		result.add_animation(STANDING, OfficeClips._bake(rig, model, {"room": true, "length": STANDING_TIME, "keys": _standing()}))
		result.add_animation(PLUG_IN, OfficeClips._bake(rig, model, {"room": true, "length": 1.9, "keys": _plug_in()}))
		_libraries[model] = result
	return _libraries[model]


## Plays a movement on top of the normal animation.
static func play(look: CharacterLook, clip: StringName, blend: float) -> void:
	var player := _player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.speed_scale = 1.0
	player.play(_path(clip), blend)


## Back to what he was doing, unless something else already took over.
static func finish(look: CharacterLook, clip: StringName) -> void:
	var player := _player_of(look)
	if player.current_animation == _path(clip):
		player.play(CharacterLook.CLIPS[look.action], 0.25)


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


static func _typing_pose() -> Dictionary:
	return OfficeClips._typing()[0][1]


static func _flinch() -> Array:
	var start := _typing_pose()
	var shake := {"lean": Vector3(6, 0, 0), "spine": Vector3(-2, -6, 0), "head": Vector3(-14, -22, 0),
		"hand_r": Vector3(0.24, 1.12, -0.28), "elbow_r": Vector3(1, -0.6, 0.3),
		"fingers_r": Vector3(0.1, 0.4, -1), "palm_r": Vector3(-0.3, -1, 0), "curl_r": 0.1,
		"hand_l": Vector3(-0.16, 0.86, -0.28)}
	var keys: Array = [
		[0.0, start],
		[0.1, {"lean": Vector3(16, 0, 0), "spine": Vector3(6, 0, 0), "head": Vector3(8, 0, 0),
			"hand_r": Vector3(0.40, 1.42, -0.12), "elbow_r": Vector3(1, -0.5, 0.2),
			"fingers_r": Vector3(0.4, 1, 0), "palm_r": Vector3(0, 0, -1), "curl_r": 0.0,
			"hand_l": Vector3(-0.30, 1.16, -0.24), "elbow_l": Vector3(-1, -0.6, 0.3),
			"fingers_l": Vector3(-0.3, 1, -0.2), "palm_l": Vector3(0, 0, -1), "curl_l": 0.0}],
		[0.4, {}],
		[0.55, shake],
	]
	for i in 6:
		keys.append([0.62 + i * 0.09, {"hand_r": Vector3(0.38 if i % 2 == 0 else 0.20, 1.16, -0.30)}])
	keys.append([1.3, {"lean": Vector3(-10, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(6, 4, 0),
		"hand_r": Vector3(0.18, 1.20, -0.40), "fingers_r": Vector3(0, 0.2, -1), "palm_r": Vector3(-0.6, -1, 0),
		"hand_l": Vector3(-0.2, 0.80, -0.33), "fingers_l": Vector3(0.12, -0.12, -1), "palm_l": Vector3(0, -1, 0)}])
	for tap in FLINCH_TAPS:
		keys.append([tap, {"lean": Vector3(-24, 0, 0), "hand_r": Vector3(0.17, 1.10, -0.68)}])
		keys.append([tap + 0.13, {"lean": Vector3(-14, 0, 0), "hand_r": Vector3(0.18, 1.22, -0.46)}])
	keys.append([2.4, start])
	keys.append([2.6, start])
	return keys


static func _plug_in() -> Array:
	var start := _typing_pose()
	var reach := {"lean": Vector3(-30, -8, 0), "spine": Vector3(-16, -8, 0), "head": Vector3(-6, -24, 0),
		"hand_r": Vector3(0.40, 0.83, -0.70), "elbow_r": Vector3(1, 0.1, 0.4),
		"fingers_r": Vector3(0.05, -0.1, -1), "palm_r": Vector3(-1, 0, 0), "curl_r": 0.6,
		"hand_l": Vector3(-0.2, 0.80, -0.36)}
	return [
		[0.0, start],
		[0.5, reach],
		# First he sits next to it.
		[0.68, {"hand_r": Vector3(0.44, 0.87, -0.68)}],
		[0.84, {"hand_r": Vector3(0.37, 0.82, -0.69)}],
		[1.02, {"hand_r": Vector3(0.40, 0.85, -0.62)}],
		[PLUG_CLICK, {"lean": Vector3(-34, -8, 0), "hand_r": Vector3(0.40, 0.81, -0.76)}],
		[1.35, {}],
		[PLUG_TIME, start],
		[1.9, start],
	]


static func _seated() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var start := _typing_pose()
	var keys: Array = [[0.0, start]]
	# Hands are stuck to the keyboard, the rest wants to get away.
	for i in range(1, 26):
		var side := 1.0 if i % 2 == 0 else -1.0
		keys.append([i * 0.05, {
			"hips": Vector3(0.02 * side, 0.61 + 0.025 * side, 0.03),
			"lean": Vector3(4.0 + 4.0 * side, 0, 5.0 * side),
			"spine": Vector3(6.0 + 7.0 * side, rng.randf_range(-7, 7), 0),
			"head": Vector3(16.0 + 14.0 * side, rng.randf_range(-24, 24), 14.0 * side),
			"foot_l": Vector3(-0.46, 0.30 + 0.05 * side, -0.38), "foot_r": Vector3(0.46, 0.30 - 0.05 * side, -0.38),
			"toe_l": Vector3(40, 25, 0), "toe_r": Vector3(40, -25, 0),
			"hand_l": Vector3(-0.15, 0.80, -0.34), "hand_r": Vector3(0.15, 0.80, -0.34),
			"elbow_l": Vector3(-1, 0.5, 0), "elbow_r": Vector3(1, 0.5, 0), "curl_l": 0.0, "curl_r": 0.0,
		}])
	keys.append_array([
		[POP + 0.1, {
			"hips": Vector3(0, 0.63, 0.10), "lean": Vector3(20, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(14, 0, 0),
			"hand_l": Vector3(-0.46, 1.36, -0.12), "hand_r": Vector3(0.46, 1.36, -0.12),
			"fingers_l": Vector3(-0.6, 0.8, -0.3), "fingers_r": Vector3(0.6, 0.8, -0.3),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1)}],
		# Bolt upright, hands still in typing position. For a moment nothing happens.
		[POP + 0.3, {
			"hips": Vector3(0, 0.565, 0.03), "lean": Vector3(2, 0, 0), "spine": Vector3(0, 0, 0), "head": Vector3(0, 0, 0),
			"foot_l": Vector3(-0.30, 0.022, -0.34), "foot_r": Vector3(0.30, 0.022, -0.34),
			"toe_l": Vector3(0, 20, 0), "toe_r": Vector3(0, -20, 0),
			"hand_l": Vector3(-0.20, 1.02, -0.34), "hand_r": Vector3(0.20, 1.02, -0.34),
			"fingers_l": Vector3(0, 0.25, -1), "fingers_r": Vector3(0, 0.25, -1),
			"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0), "curl_l": 0.25, "curl_r": 0.25}],
		[POP + 0.75, {"lean": Vector3(4, 0, 0)}],
		[BONK - 0.3, {"lean": Vector3(9, 0, 0), "head": Vector3(4, 0, 0)}],
		[BONK, {
			"hips": Vector3(0, 0.565, -0.02), "lean": Vector3(-44, 0, 0), "spine": Vector3(-34, 0, 0), "head": Vector3(8, 0, 0),
			"hand_l": Vector3(-0.38, 0.80, -0.46), "elbow_l": Vector3(-1, 0.2, 0.4),
			"fingers_l": Vector3(-0.2, 0, -1), "curl_l": 0.35,
			"hand_r": Vector3(0.42, 0.86, -0.36), "elbow_r": Vector3(1, 0.2, 0.4),
			"fingers_r": Vector3(0.3, 0, -1), "curl_r": 0.35}],
		[BONK + 0.12, {"lean": Vector3(-38, 0, 0), "head": Vector3(12, 8, 0)}],
		[BONK + 0.26, {"lean": Vector3(-44, 0, 0), "head": Vector3(8, 14, 0)}],
		# The right arm slides off the desk.
		[BONK + 0.55, {"hand_r": Vector3(0.42, 0.45, -0.22), "elbow_r": Vector3(0.6, 0, 1),
			"fingers_r": Vector3(0, -1, -0.1), "palm_r": Vector3(-1, 0, 0)}],
		[BONK + 0.75, {"hand_r": Vector3(0.40, 0.46, -0.02)}],
		[BONK + 0.95, {"hand_r": Vector3(0.42, 0.45, -0.18)}],
		[BONK + 1.15, {"hand_r": Vector3(0.41, 0.45, -0.11)}],
		# Last twitch of the left hand, on the enter key.
		[TWITCH, {}],
		[TWITCH + 0.05, {"hand_l": Vector3(-0.36, 0.90, -0.46), "curl_l": 0.0}],
		[TWITCH + 0.15, {"hand_l": Vector3(-0.38, 0.80, -0.46), "curl_l": 0.35}],
		[4.4, {}],
	])
	return keys


static func _standing() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var keys: Array = [[0.0, OfficeClips.STANDING]]
	for i in range(1, roundi(STANDING_TIME / 0.05) + 1):
		var side := 1.0 if i % 2 == 0 else -1.0
		keys.append([i * 0.05, {
			"hips": Vector3(0.03 * side, 0.90 + 0.03 * side, 0.03), "lean": Vector3(5, 0, 5.0 * side),
			"spine": Vector3(5.0 + 6.0 * side, rng.randf_range(-8, 8), 0),
			"head": Vector3(12.0 * side, rng.randf_range(-24, 24), 14.0 * side),
			"foot_l": Vector3(-0.24, 0.06 + 0.04 * side, 0.02), "foot_r": Vector3(0.24, 0.06 - 0.04 * side, 0.02),
			"hand_l": Vector3(-0.52, 1.22 + 0.05 * side, -0.05), "hand_r": Vector3(0.52, 1.22 - 0.05 * side, -0.05),
			"elbow_l": Vector3(0, -1, 0.4), "elbow_r": Vector3(0, -1, 0.4),
			"fingers_l": Vector3(-1, 0.4, 0), "fingers_r": Vector3(1, 0.4, 0),
			"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0), "curl_l": 0.0, "curl_r": 0.0,
		}])
	return keys
