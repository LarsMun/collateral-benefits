class_name StaffFightClips
extends RefCounted
## Movements for whoever fights or is startled, in the notation of OfficeClips. Play them
## via Person.pose. For a swing, HIT_TIME is the moment it hits.

const LIBRARY := &"fight"
const THROW := &"throw"
## With two hands above the head, for heavy things.
const LOB := &"lob"
const PUNCH := &"punch"
const SMASH := &"smash"
const BATON := &"baton"
const BATON_BACK := &"baton_back"
## Slowly above the head, and then everything into it.
const BATON_HEAVY := &"baton_heavy"
const OFF_BALANCE := &"off_balance"
const COWER := &"cower"
const FREEZE := &"freeze"
const HURT := &"hurt"
const GRAB := &"grab"

const HIT_TIME := 0.6

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		var clips := {
			THROW: {"length": 1.1, "keys": _throwing()},
			LOB: {"length": 1.1, "keys": _lobbing()},
			PUNCH: {"length": 1.0, "keys": _punching()},
			SMASH: {"length": 1.0, "keys": _smashing()},
			BATON: {"length": 1.0, "keys": _sweeping(false)},
			BATON_BACK: {"length": 1.0, "keys": _sweeping(true)},
			BATON_HEAVY: {"length": 1.1, "keys": _crushing()},
			OFF_BALANCE: {"length": 0.9, "loops": true, "keys": _reeling()},
			COWER: {"length": 0.8, "loops": true, "keys": _cowering()},
			FREEZE: {"length": 0.3, "loops": true, "keys": _freezing()},
			HURT: {"length": 0.45, "keys": _hurting()},
			GRAB: {"length": 0.4, "keys": _grabbing()},
		}
		for id: StringName in clips:
			clips[id]["base"] = "Idle_Neutral"
			result.add_animation(id, OfficeClips._bake(rig, model, clips[id]))
		_libraries[model] = result
	return _libraries[model]


static func play(look: CharacterLook, clip: StringName, speed: float = 1.0) -> void:
	var player := _player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	if look.is_busy():
		look.action = CharacterLook.Action.IDLE # otherwise the fright or stagger gets stuck
	var path := "%s/%s" % [LIBRARY, clip]
	player.speed_scale = speed
	if player.current_animation == path and player.get_animation(path).loop_mode != Animation.LOOP_NONE:
		return
	if player.current_animation == path:
		player.stop(true)
	player.play(path, 0.08 if clip == HURT else 0.12)


## Back to what he was doing, unless something else already took over.
static func finish(look: CharacterLook) -> void:
	if _player_of(look).assigned_animation.begins_with(LIBRARY + "/"):
		look._start(look.action, 1.0, 0.2)


## Point in the right hand: -Z is the thumb side. For what he holds.
static func grip_of(look: CharacterLook) -> Node3D:
	var known := look._skeleton.get_node_or_null("FightGrip/Palm") as Node3D
	if known != null:
		return known
	var attachment := BoneAttachment3D.new()
	attachment.name = "FightGrip"
	look._skeleton.add_child(attachment)
	attachment.bone_name = "Wrist.R"
	var palm := Node3D.new()
	palm.name = "Palm"
	var rest := look._skeleton.get_bone_global_rest(look._skeleton.find_bone("Wrist.R"))
	palm.transform = rest.affine_inverse() * CharacterParts.placement(look.appearance.model).affine_inverse() \
			* Transform3D(Basis.IDENTITY, AccessoryBuilder._palm(look.appearance, "R") + Vector3(0, -0.04, 0))
	attachment.add_child(palm)
	return palm


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


## Fighting stance: fists in front of the chest, knees loose.
static func _ready_stance() -> Dictionary:
	return {
		"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.9, "curl_r": 0.9,
		"hand_l": Vector3(-0.15, 1.32, -0.33), "hand_r": Vector3(0.2, 1.25, -0.24),
		"elbow_l": Vector3(-0.8, -1, 0.3), "elbow_r": Vector3(0.8, -1, 0.3),
		"fingers_l": Vector3(0.4, 0.6, -0.6), "fingers_r": Vector3(-0.4, 0.6, -0.6),
		"palm_l": Vector3(1, 0, 0.3), "palm_r": Vector3(-1, 0, 0.3),
		"spine": Vector3(-6, 0, 0), "head": Vector3(4, 0, 0), "hop": Vector3(0, -0.03, 0),
	}


static func _throwing() -> Array:
	return [
		[0.0, _ready_stance()],
		[0.35, {"hand_r": Vector3(0.44, 1.58, 0.24), "elbow_r": Vector3(1, -0.2, 0.4), "fingers_r": Vector3(0.1, 1, 0.3), "palm_r": Vector3(0, 0.2, -1),
			"hand_l": Vector3(-0.2, 1.45, -0.46), "fingers_l": Vector3(0, 0.3, -1), "curl_l": 0.2,
			"spine": Vector3(12, -26, 0), "head": Vector3(-4, 20, 0), "hop": Vector3(0, 0, 0.06)}],
		[0.48, {"spine": Vector3(16, -32, 0), "hand_r": Vector3(0.46, 1.56, 0.28)}],
		[0.6, {"hand_r": Vector3(0.16, 1.68, -0.44), "elbow_r": Vector3(1, 0, 0), "fingers_r": Vector3(0, 0.4, -1), "palm_r": Vector3(0, -1, -0.3),
			"hand_l": Vector3(-0.3, 1.1, -0.05), "spine": Vector3(-18, 22, 0), "head": Vector3(8, -14, 0), "hop": Vector3(0, 0, -0.1)}],
		[0.74, {"hand_r": Vector3(-0.08, 1.08, -0.4), "fingers_r": Vector3(-0.3, -0.7, -0.6), "spine": Vector3(-26, 26, 0)}],
		[1.1, _ready_stance()],
	]


static func _lobbing() -> Array:
	var high := {"hand_l": Vector3(-0.17, 1.8, 0.08), "hand_r": Vector3(0.17, 1.8, 0.08),
		"elbow_l": Vector3(-1, 0, -0.4), "elbow_r": Vector3(1, 0, -0.4),
		"fingers_l": Vector3(0.1, 1, 0.3), "fingers_r": Vector3(-0.1, 1, 0.3),
		"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0),
		"curl_l": 0.3, "curl_r": 0.3, "spine": Vector3(18, 0, 0), "head": Vector3(-10, 0, 0), "hop": Vector3(0, 0, 0.06)}
	return [
		[0.0, _ready_stance()],
		[0.36, high],
		[0.48, {"spine": Vector3(24, 0, 0)}],
		[0.6, {"hand_l": Vector3(-0.15, 1.62, -0.42), "hand_r": Vector3(0.15, 1.62, -0.42),
			"fingers_l": Vector3(0, 0.4, -1), "fingers_r": Vector3(0, 0.4, -1), "spine": Vector3(-24, 0, 0), "head": Vector3(12, 0, 0), "hop": Vector3(0, 0.05, -0.1)}],
		[0.76, {"hand_l": Vector3(-0.16, 1.15, -0.44), "hand_r": Vector3(0.16, 1.15, -0.44), "hop": Vector3(0, -0.02, -0.1)}],
		[1.1, _ready_stance()],
	]


static func _punching() -> Array:
	return [
		[0.0, _ready_stance()],
		[0.34, {"hand_r": Vector3(0.36, 1.28, 0.16), "elbow_r": Vector3(0.7, -0.3, 1), "fingers_r": Vector3(-0.1, 0.2, -1),
			"spine": Vector3(4, -26, 0), "head": Vector3(0, 20, 0), "hop": Vector3(0, -0.04, 0.05)}],
		[0.5, {"spine": Vector3(8, -34, 0)}],
		[0.6, {"hand_r": Vector3(0.02, 1.46, -0.54), "elbow_r": Vector3(1, 0, 0.2), "fingers_r": Vector3(-0.1, 0, -1), "palm_r": Vector3(-0.3, -1, 0),
			"hand_l": Vector3(-0.24, 1.2, -0.1), "spine": Vector3(-14, 26, 0), "head": Vector3(6, -16, 0), "hop": Vector3(0, -0.02, -0.12)}],
		[0.7, {}],
		[1.0, _ready_stance()],
	]


static func _smashing() -> Array:
	return [
		[0.0, _ready_stance()],
		[0.36, {"hand_r": Vector3(0.24, 1.8, 0.06), "elbow_r": Vector3(1, 0.1, -0.2), "fingers_r": Vector3(-0.1, 1, 0.3), "palm_r": Vector3(-0.6, 0.2, -1),
			"spine": Vector3(14, -10, 0), "hop": Vector3(0, 0.03, 0.03)}],
		[0.5, {"spine": Vector3(18, -14, 0)}],
		[0.6, {"hand_r": Vector3(0.1, 1.36, -0.52), "fingers_r": Vector3(-0.2, -0.1, -1), "palm_r": Vector3(-1, 0, 0), "spine": Vector3(-26, 10, 0), "hop": Vector3(0, -0.03, -0.1)}],
		[0.68, {"hand_r": Vector3(0.06, 1.12, -0.46)}],
		[1.0, _ready_stance()],
	]


## Sideways blow with the baton, forehand or backhand.
static func _sweeping(back: bool) -> Array:
	var side := -1.0 if back else 1.0
	return [
		[0.0, _ready_stance()],
		[0.34, {"hand_r": Vector3(-0.22, 1.5, -0.2) if back else Vector3(0.46, 1.52, 0.14),
			"elbow_r": Vector3(0.6, 0, -1) if back else Vector3(1, -0.4, 0.4), "fingers_r": Vector3(-0.8, 0.6, 0) if back else Vector3(0.2, 1, 0.2),
			"palm_r": Vector3(0, 0, 1) if back else Vector3(-0.4, 0, -1), "spine": Vector3(4, -24 * side, 0), "head": Vector3(0, 20 * side, 0), "hop": Vector3(0, 0, 0.05)}],
		[0.5, {"spine": Vector3(8, -30 * side, 0)}],
		[0.6, {"hand_r": Vector3(0.1, 1.36, -0.52), "elbow_r": Vector3(1, -0.2, 0), "fingers_r": Vector3(0, 0.1, -1), "palm_r": Vector3(-side, 0, 0),
			"spine": Vector3(-14, 6 * side, 0), "head": Vector3(6, -4 * side, 0), "hop": Vector3(0, -0.02, -0.12)}],
		[0.7, {"hand_r": Vector3(0.42, 1.2, -0.2) if back else Vector3(-0.2, 1.16, -0.3), "spine": Vector3(-12, 28 * side, 0)}],
		[1.0, _ready_stance()],
	]


static func _crushing() -> Array:
	return [
		[0.0, _ready_stance()],
		[0.3, {"hand_l": Vector3(-0.02, 1.84, 0.1), "hand_r": Vector3(0.09, 1.86, 0.1),
			"elbow_l": Vector3(-1, 0.1, -0.4), "elbow_r": Vector3(1, 0.1, -0.4), "fingers_l": Vector3(0.6, 0.8, 0), "fingers_r": Vector3(-0.6, 0.8, 0),
			"palm_l": Vector3(0, -0.4, -1), "palm_r": Vector3(0, -0.4, -1), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "hop": Vector3(0, 0.05, 0.08)}],
		[0.52, {"spine": Vector3(28, 0, 0), "hop": Vector3(0, 0.09, 0.1)}],
		[0.6, {"hand_l": Vector3(-0.05, 1.12, -0.5), "hand_r": Vector3(0.05, 1.12, -0.52),
			"fingers_l": Vector3(0.5, -0.6, -0.6), "fingers_r": Vector3(-0.5, -0.6, -0.6), "palm_l": Vector3(0.6, -0.6, 0), "palm_r": Vector3(-0.6, -0.6, 0),
			"spine": Vector3(-46, 0, 0), "head": Vector3(20, 0, 0), "hop": Vector3(0, -0.08, -0.2)}],
		[1.1, {"spine": Vector3(-40, 6, 0)}],
	]


## Bent forward, arms flailing: he is trying to keep his balance.
static func _reeling() -> Array:
	var start := _ready_stance().merged({"spine": Vector3(-38, -8, 10), "head": Vector3(16, 10, 0), "hop": Vector3(-0.04, -0.08, -0.08), "curl_l": 0.1,
		"hand_l": Vector3(-0.5, 1.3, -0.2), "hand_r": Vector3(0.44, 1.0, -0.2), "fingers_l": Vector3(-1, 0.2, 0), "fingers_r": Vector3(0.6, -0.8, 0)}, true)
	return [
		[0.0, start],
		[0.45, {"spine": Vector3(-30, 12, -10), "head": Vector3(6, -14, 0), "hop": Vector3(0.05, -0.06, -0.02),
			"hand_l": Vector3(-0.44, 1.0, -0.2), "hand_r": Vector3(0.5, 1.3, -0.15), "fingers_l": Vector3(-0.6, -0.8, 0), "fingers_r": Vector3(1, 0.2, 0)}],
		[0.9, start],
	]


## Crouching, hands above the head.
static func _cowering() -> Array:
	var start := {
		"hips": Vector3(0, 0.36, 0.14), "lean": Vector3(-26, 0, 0), "spine": Vector3(-34, 0, 0), "head": Vector3(-22, 0, 0),
		"foot_l": Vector3(-0.16, 0.022, -0.1), "foot_r": Vector3(0.16, 0.05, 0.14),
		"knee_l": Vector3(-0.3, 0.4, -1), "knee_r": Vector3(0.3, 0.2, -1),
		"toe_l": Vector3(0, 10, 0), "toe_r": Vector3(-24, -10, 0),
		"hand_l": Vector3(-0.09, 1.74, -0.12), "hand_r": Vector3(0.09, 1.75, -0.1),
		"elbow_l": Vector3(-1, -0.2, -0.5), "elbow_r": Vector3(1, -0.2, -0.5),
		"fingers_l": Vector3(0.7, 0.3, 0.6), "fingers_r": Vector3(-0.7, 0.3, 0.6),
		"palm_l": Vector3(0, -1, 0.2), "palm_r": Vector3(0, -1, 0.2),
		"curl_l": 0.2, "curl_r": 0.2, "arm_l": 1.0, "arm_r": 1.0,
	}
	var keys: Array = [[0.0, start]]
	for i in 3:
		keys.append([0.2 + i * 0.2, {"head": Vector3(-22, 3 if i % 2 == 0 else -3, 0), "spine": Vector3(-34, 0, 1.5 if i % 2 == 0 else -1.5)}])
	keys.append([0.8, start])
	return keys


## Rigid, hands half raised, trembling.
static func _freezing() -> Array:
	var start := {
		"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.1, "curl_r": 0.1,
		"hand_l": Vector3(-0.25, 1.36, -0.26), "hand_r": Vector3(0.25, 1.38, -0.25),
		"elbow_l": Vector3(-1, -0.9, 0.2), "elbow_r": Vector3(1, -0.9, 0.2),
		"fingers_l": Vector3(-0.2, 1, -0.2), "fingers_r": Vector3(0.2, 1, -0.2),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1),
		"spine": Vector3(10, 0, 0), "head": Vector3(4, 0, 0),
	}
	return [
		[0.0, start],
		[0.1, {"hand_l": Vector3(-0.26, 1.375, -0.26), "hand_r": Vector3(0.245, 1.37, -0.25), "head": Vector3(4, 1.5, 0)}],
		[0.2, {"hand_l": Vector3(-0.245, 1.355, -0.26), "hand_r": Vector3(0.26, 1.385, -0.25), "head": Vector3(4, -1.5, 0)}],
		[0.3, start],
	]


static func _hurting() -> Array:
	return [
		[0.0, {"arm_l": 0.0, "arm_r": 0.0, "curl_l": 0.2, "curl_r": 0.2, "spine": Vector3.ZERO, "head": Vector3.ZERO, "hop": Vector3.ZERO,
			"hand_l": Vector3(-0.3, 1.3, -0.3), "hand_r": Vector3(0.12, 1.25, -0.2), "elbow_l": Vector3(-1, -0.4, 0), "elbow_r": Vector3(1, -0.6, 0),
			"fingers_l": Vector3(-0.4, 0.6, -0.6), "fingers_r": Vector3(-1, 0.1, 0), "palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, 1)}],
		[0.09, {"arm_l": 0.9, "arm_r": 0.9, "spine": Vector3(-22, 14, 8), "head": Vector3(18, -16, 8), "hop": Vector3(0, -0.05, 0.08)}],
		[0.28, {"spine": Vector3(-14, 8, 4), "head": Vector3(6, -8, 4), "hop": Vector3(0, -0.02, 0.05)}],
		[0.45, {"arm_l": 0.0, "arm_r": 0.0, "spine": Vector3.ZERO, "head": Vector3.ZERO, "hop": Vector3.ZERO}],
	]


static func _grabbing() -> Array:
	return [
		[0.0, _ready_stance()],
		[0.2, {"hand_r": Vector3(0.42, 0.88, -0.3), "fingers_r": Vector3(0.2, -0.8, -0.6), "palm_r": Vector3(0, -1, 0.3), "curl_r": 0.1, "spine": Vector3(-22, -14, -8)}],
		[0.4, _ready_stance()],
	]
