class_name WindowClips
extends RefCounted
## Movements for the window accident, in the same notation as OfficeClips. He stands
## 1.04 m from the window. At MEND he looks at it, for the rest he stands with
## his back to it, so the window is at +Z.

const LIBRARY := &"window"
## Stepping back and leaning with his backside against the window.
const LEAN := &"lean"
## The window gives way: windmilling arms and jumping upright.
const STUMBLE := &"stumble"
## Straightening the window and knocking on it.
const MEND := &"mend"
## Backwards out, hanging for a moment, looking, waving and falling.
const OUT := &"out"

## Moments where picture and sound have to line up.
const LEAN_TOUCH := 0.85
const STUMBLE_TIME := 0.95
const MEND_GRAB := 0.35
const MEND_FIXED := 0.95
const MEND_KNOCK := 1.32
const MEND_TIME := 2.2
## Whoever slips is already lying flat: they start here.
const OUT_FLAT := 0.22
const OUT_LOOK_DOWN := 1.4
const OUT_DROP := 2.75

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


## Computes the movements ahead, so the picture does not stutter.
static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		result.add_animation(LEAN, OfficeClips._bake(rig, model, {"room": true, "length": 7.0, "keys": _lean()}))
		result.add_animation(STUMBLE, OfficeClips._bake(rig, model, {"room": true, "length": 1.4, "keys": _stumble()}))
		result.add_animation(MEND, OfficeClips._bake(rig, model, {"room": true, "length": MEND_TIME, "keys": _mend()}))
		result.add_animation(OUT, OfficeClips._bake(rig, model, {"room": true, "length": 4.4, "keys": _out()}))
		_libraries[model] = result
	return _libraries[model]


## Plays a movement on top of the normal animation.
static func play(look: CharacterLook, clip: StringName, blend: float, from: float = 0.0) -> void:
	var player := _player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.speed_scale = 1.0
	player.play(_path(clip), blend)
	player.seek(from)


static func is_playing(look: CharacterLook, clip: StringName) -> bool:
	return _player_of(look).assigned_animation == _path(clip)


## Back to what he was doing, unless something else already took over.
static func finish(look: CharacterLook) -> void:
	var player := _player_of(look)
	if player.assigned_animation.begins_with(LIBRARY + "/"):
		player.play(CharacterLook.CLIPS[look.action], 0.3)


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


## Arms crossed, ankles crossed.
static func _leaning_pose() -> Dictionary:
	return OfficeClips.STANDING.merged({
		"hips": Vector3(0, 0.79, 0.80), "lean": Vector3(7, 0, 0), "spine": Vector3(-5, 0, 0), "head": Vector3(4, 0, 0),
		"foot_l": Vector3(-0.08, 0.022, 0.44), "foot_r": Vector3(-0.17, 0.05, 0.36),
		"toe_l": Vector3(0, 12, 0), "toe_r": Vector3(-28, 14, 0),
		"hand_l": Vector3(0.13, 1.10, 0.55), "hand_r": Vector3(-0.14, 1.16, 0.52),
		"elbow_l": Vector3(-1, -0.7, -0.2), "elbow_r": Vector3(1, -0.7, -0.2),
		"fingers_l": Vector3(1, 0.1, 0.25), "fingers_r": Vector3(-1, 0.1, 0.25),
		"palm_l": Vector3(0, -0.2, 1), "palm_r": Vector3(0, -0.2, 1), "curl_l": 0.35, "curl_r": 0.35,
	}, true)


static func _lean() -> Array:
	return [
		[0.0, OfficeClips.STANDING],
		[0.2, {"hips": Vector3(0, 0.88, 0.14), "foot_r": Vector3(0.12, 0.09, 0.24)}],
		[0.36, {"hips": Vector3(0, 0.86, 0.30), "foot_r": Vector3(0.12, 0.022, 0.42)}],
		[0.54, {"hips": Vector3(0, 0.84, 0.50), "foot_l": Vector3(-0.12, 0.09, 0.26)}],
		[0.68, {"hips": Vector3(0, 0.81, 0.66), "lean": Vector3(3, 0, 0), "foot_l": Vector3(-0.08, 0.022, 0.44)}],
		[LEAN_TOUCH, {"hips": Vector3(0, 0.77, 0.81), "lean": Vector3(12, 0, 0), "head": Vector3(-6, 0, 0),
			"hand_l": Vector3(-0.10, 1.02, 0.50), "hand_r": Vector3(0.12, 1.06, 0.50)}],
		[1.15, _leaning_pose()],
		[1.9, {"head": Vector3(2, 24, 0)}],
		[3.0, {"head": Vector3(4, 20, 0), "spine": Vector3(-3, 0, 0)}],
		[3.6, {"head": Vector3(8, -18, 0)}],
		[5.0, {"head": Vector3(6, -14, 0), "spine": Vector3(-5, 0, 0)}],
		[7.0, _leaning_pose()],
	]


static func _stumble() -> Array:
	return [
		[0.0, _leaning_pose()],
		[0.12, {
			"hips": Vector3(0, 0.80, 0.90), "lean": Vector3(26, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(-20, 0, 0),
			"foot_r": Vector3(0.16, 0.34, 0.22), "toe_r": Vector3(35, -8, 0),
			"hand_l": Vector3(-0.60, 1.40, 0.80), "hand_r": Vector3(0.60, 1.40, 0.80),
			"elbow_l": Vector3(-0.6, -1, 0), "elbow_r": Vector3(0.6, -1, 0),
			"fingers_l": Vector3(-1, 0.3, 0), "fingers_r": Vector3(1, 0.3, 0),
			"palm_l": Vector3(0, -0.3, -1), "palm_r": Vector3(0, -0.3, -1), "curl_l": 0.0, "curl_r": 0.0}],
		[0.24, {"hand_l": Vector3(-0.36, 1.78, 0.95), "hand_r": Vector3(0.52, 0.98, 0.70), "foot_r": Vector3(0.2, 0.44, 0.16)}],
		[0.36, {"hand_l": Vector3(-0.60, 1.0, 0.60), "hand_r": Vector3(0.36, 1.78, 0.90), "lean": Vector3(18, 0, 0)}],
		[0.48, {"hand_l": Vector3(-0.40, 1.65, 0.50), "hand_r": Vector3(0.60, 1.1, 0.45), "hips": Vector3(0, 0.82, 0.62),
			"lean": Vector3(-4, 0, 0), "foot_r": Vector3(0.14, 0.12, 0.06)}],
		[0.62, {"hips": Vector3(0, 0.80, 0.24), "lean": Vector3(-16, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(14, 0, 0),
			"foot_r": Vector3(0.14, 0.022, 0.0), "toe_r": Vector3(0, -8, 0), "foot_l": Vector3(-0.12, 0.10, 0.22), "toe_l": Vector3(-20, 8, 0),
			"hand_l": Vector3(-0.42, 1.25, -0.10), "hand_r": Vector3(0.42, 1.25, -0.10)}],
		# Bolt upright, hands on the chest. Did anyone see that?
		[0.8, {"hips": Vector3(0, 0.90, 0.02), "lean": Vector3(3, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(4, -26, 0),
			"foot_l": Vector3(-0.12, 0.022, 0.02), "toe_l": Vector3(0, 8, 0),
			"hand_l": Vector3(-0.07, 1.22, -0.22), "hand_r": Vector3(0.07, 1.18, -0.24),
			"elbow_l": Vector3(-1, -0.6, 0), "elbow_r": Vector3(1, -0.6, 0),
			"fingers_l": Vector3(0.9, 0.5, 0), "fingers_r": Vector3(-0.9, 0.5, 0),
			"palm_l": Vector3(0, 0, 1), "palm_r": Vector3(0, 0, 1)}],
		[STUMBLE_TIME, {"head": Vector3(4, 26, 0)}],
		[1.4, {}],
	]


static func _mend() -> Array:
	var grip := {
		"hips": Vector3(0, 0.84, -0.32), "lean": Vector3(-6, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(10, 0, 0),
		"foot_r": Vector3(0.16, 0.022, -0.42), "foot_l": Vector3(-0.14, 0.03, 0.0),
		"hand_l": Vector3(-0.46, 1.30, -0.86), "hand_r": Vector3(0.46, 1.30, -0.86),
		"elbow_l": Vector3(-1, -0.8, 0.2), "elbow_r": Vector3(1, -0.8, 0.2),
		"fingers_l": Vector3(-0.2, 1, -0.2), "fingers_r": Vector3(0.2, 1, -0.2),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.1, "curl_r": 0.1,
	}
	var knuckles := {
		"hips": Vector3(0, 0.88, -0.24), "head": Vector3(-2, -14, 0), "lean": Vector3(-2, 0, 0),
		"hand_l": Vector3(-0.24, 0.98, -0.30), "fingers_l": Vector3(0, -1, -0.15), "palm_l": Vector3(1, 0, 0),
		"hand_r": Vector3(0.16, 1.36, -0.66), "fingers_r": Vector3(-0.1, 0.5, -1), "palm_r": Vector3(-0.2, -1, -0.4), "curl_r": 0.95,
	}
	return [
		[0.0, OfficeClips.STANDING],
		[0.16, {"foot_r": Vector3(0.16, 0.10, -0.22), "hips": Vector3(0, 0.88, -0.16),
			"hand_l": Vector3(-0.36, 1.25, -0.5), "hand_r": Vector3(0.36, 1.25, -0.5)}],
		[MEND_GRAB, grip],
		# Lifting, with straight arms and a hollow back.
		[0.5, {"hips": Vector3(0, 0.78, -0.30)}],
		[MEND_FIXED, {"hips": Vector3(0, 0.92, -0.36), "lean": Vector3(5, 0, 0), "spine": Vector3(6, 0, 0),
			"hand_l": Vector3(-0.46, 1.44, -0.86), "hand_r": Vector3(0.46, 1.44, -0.86)}],
		[1.05, {}],
		[1.24, knuckles],
		[MEND_KNOCK, {"hand_r": Vector3(0.16, 1.36, -0.83)}],
		[1.42, {"hand_r": Vector3(0.16, 1.36, -0.68)}],
		[1.52, {"hand_r": Vector3(0.16, 1.36, -0.83)}],
		[1.66, {"hand_r": Vector3(0.16, 1.30, -0.58)}],
		# Satisfied little nod.
		[1.78, {"head": Vector3(-20, -6, 0)}],
		[1.9, {"head": Vector3(6, 0, 0), "foot_r": Vector3(0.14, 0.07, -0.16), "hips": Vector3(0, 0.885, -0.08)}],
		[MEND_TIME, OfficeClips.STANDING],
	]


static func _out() -> Array:
	# Hangs still in the air, feet searching for a floor.
	var hanging := OfficeClips.STANDING.merged({
		"hips": Vector3(0, 0.89, 0.02), "head": Vector3(26, 0, 0),
		"foot_l": Vector3(-0.11, 0.05, 0.05), "foot_r": Vector3(0.11, 0.07, 0.02),
		"toe_l": Vector3(-32, 8, 0), "toe_r": Vector3(-32, -8, 0),
		"hand_l": Vector3(-0.36, 1.02, -0.05), "hand_r": Vector3(0.36, 1.02, -0.05),
		"fingers_l": Vector3(-0.6, -0.8, -0.2), "fingers_r": Vector3(0.6, -0.8, -0.2),
		"palm_l": Vector3(0.6, -0.7, 0), "palm_r": Vector3(-0.6, -0.7, 0), "curl_l": 0.05, "curl_r": 0.05,
	}, true)
	var keys: Array = [
		[0.0, _leaning_pose()],
		[0.09, {
			"hips": Vector3(0, 0.80, 0.92), "lean": Vector3(34, 0, 0), "spine": Vector3(6, 0, 0), "head": Vector3(-18, 0, 0),
			"foot_l": Vector3(-0.14, 0.30, 0.20), "foot_r": Vector3(0.14, 0.42, 0.16),
			"knee_l": Vector3(-0.2, 1, -0.6), "knee_r": Vector3(0.2, 1, -0.6),
			"toe_l": Vector3(45, 8, 0), "toe_r": Vector3(45, -8, 0),
			"hand_l": Vector3(-0.58, 1.5, 0.7), "hand_r": Vector3(0.58, 1.5, 0.7),
			"elbow_l": Vector3(-0.6, -1, 0), "elbow_r": Vector3(0.6, -1, 0),
			"fingers_l": Vector3(-0.8, 0.8, -0.2), "fingers_r": Vector3(0.8, 0.8, -0.2),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0}],
		[OUT_FLAT, {
			"hips": Vector3(0, 0.92, 0.62), "lean": Vector3(78, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(-26, 0, 0),
			"foot_l": Vector3(-0.16, 1.34, -0.02), "foot_r": Vector3(0.18, 1.18, -0.12),
			"toe_l": Vector3(85, 8, 0), "toe_r": Vector3(80, -8, 0),
			"hand_l": Vector3(-0.62, 1.28, 0.9), "hand_r": Vector3(0.62, 1.28, 0.9)}],
		[0.42, {
			"hips": Vector3(0, 0.96, 0.24), "lean": Vector3(40, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(-14, 0, 0),
			"foot_l": Vector3(-0.18, 0.72, -0.52), "foot_r": Vector3(0.2, 0.56, -0.48),
			"toe_l": Vector3(40, 8, 0), "toe_r": Vector3(40, -8, 0),
			"hand_l": Vector3(-0.62, 1.42, 0.2), "hand_r": Vector3(0.62, 1.42, 0.2)}],
		[0.66, hanging],
		[0.95, {}],
		# One foot feels whether there is something there.
		[1.08, {"foot_r": Vector3(0.12, 0.0, -0.10), "toe_r": Vector3(-46, -8, 0)}],
		[1.2, {"foot_r": Vector3(0.12, 0.08, -0.14)}],
		[1.32, {"foot_r": Vector3(0.12, 0.0, -0.10)}],
		[OUT_LOOK_DOWN, {"foot_r": Vector3(0.11, 0.06, 0.0)}],
		[OUT_LOOK_DOWN + 0.14, {"head": Vector3(-52, 0, 0), "spine": Vector3(-16, 0, 0)}],
		[1.88, {}],
		[2.04, {"head": Vector3(30, 0, 0), "spine": Vector3(0, 0, 0)}],
		[2.2, {}],
		# A little wave then.
		[2.32, {"hand_r": Vector3(0.36, 1.50, -0.18), "elbow_r": Vector3(1, -1, 0.1),
			"fingers_r": Vector3(-0.2, 1, 0), "palm_r": Vector3(0, 0, -1)}],
	]
	for i in 4:
		var side := 1.0 if i % 2 == 0 else -1.0
		keys.append([2.41 + i * 0.09, {"hand_r": Vector3(0.36 + 0.06 * side, 1.50, -0.18), "fingers_r": Vector3(0.55 * side, 1, 0)}])
	keys.append([OUT_DROP, {}])
	keys.append([OUT_DROP + 0.12, {
		"hips": Vector3(0, 0.92, 0.02), "head": Vector3(34, 0, 0),
		"hand_l": Vector3(-0.30, 1.92, 0.0), "hand_r": Vector3(0.30, 1.92, 0.0),
		"elbow_l": Vector3(-1, 0, 0), "elbow_r": Vector3(1, 0, 0),
		"fingers_l": Vector3(-0.3, 1, 0), "fingers_r": Vector3(0.3, 1, 0),
		"foot_l": Vector3(-0.24, 0.20, 0.10), "foot_r": Vector3(0.24, 0.14, -0.06)}])
	for i in 14:
		var side := 1.0 if i % 2 == 0 else -1.0
		keys.append([OUT_DROP + 0.22 + i * 0.1, {
			"hand_l": Vector3(-0.34 - 0.14 * side, 1.84, 0.1 * side), "hand_r": Vector3(0.34 - 0.14 * side, 1.84, -0.1 * side),
			"foot_l": Vector3(-0.2, 0.18, 0.16 * side), "foot_r": Vector3(0.2, 0.18, -0.16 * side)}])
	return keys
