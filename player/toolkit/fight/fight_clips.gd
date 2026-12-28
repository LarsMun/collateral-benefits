class_name FightClips
extends RefCounted
## Bewegingen van het vechten, in de notatie van OfficeClips. Ze gaan net als
## PeopleClips over de gewone animatie van CharacterLook heen.

const LIBRARY := &"fight"
## Elke uithaal raakt in de clip op deze tijd; het tempo wisselt per keer.
const STAB_HIT := 0.25
const SWAT_HIT := 0.4
const STABS: Array[StringName] = [&"jab", &"swipe", &"under", &"over"]
## Slaan met iets stomps in de rechterhand.
const BLUNT: Array[StringName] = [&"over", &"swipe"]
const SWATS: Array[StringName] = [&"swat", &"slam"]
const AIM := &"aim"
const AIM_WALK := &"aim_walk"
const THROW := &"throw"
const GUARD := &"guard"
const GUARD_WALK := &"guard_walk"
const FLINCHES: Array[StringName] = [&"flinch_a", &"flinch_b"]
const STUMBLE := &"stumble"
const TUCK := &"tuck"
const HOP := &"hop"

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		var clips := {
			&"jab": {"base": "Idle_Neutral", "length": 0.55, "keys": _jab()},
			&"swipe": {"base": "Idle_Neutral", "length": 0.55, "keys": _swipe()},
			&"under": {"base": "Idle_Neutral", "length": 0.55, "keys": _under()},
			&"over": {"base": "Idle_Neutral", "length": 0.55, "keys": _over()},
			&"swat": {"base": "Idle_Neutral", "length": 0.8, "keys": _swat()},
			&"slam": {"base": "Idle_Neutral", "length": 0.8, "keys": _slam()},
			AIM: {"base": "Idle_Neutral", "loops": true, "length": 2.0, "keys": [[0.0, _aiming()]]},
			AIM_WALK: {"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, _aiming()]]},
			THROW: {"base": "Idle_Neutral", "length": 0.45, "keys": _throwing()},
			GUARD: {"base": "Idle_Neutral", "loops": true, "length": 2.0, "keys": [[0.0, _guarding()]]},
			GUARD_WALK: {"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, _guarding()]]},
			&"flinch_a": {"base": "Idle_Neutral", "length": 0.35, "keys": _flinch(1.0)},
			&"flinch_b": {"base": "Idle_Neutral", "length": 0.35, "keys": _flinch(-1.0)},
			STUMBLE: {"base": "Idle_Neutral", "length": 0.75, "keys": _stumble()},
			TUCK: {"base": "Idle_Neutral", "length": 0.4, "keys": _tuck()},
			HOP: {"base": "Idle_Neutral", "length": 0.4, "keys": _hop()},
		}
		for id: StringName in clips:
			result.add_animation(id, OfficeClips._bake(rig, model, clips[id]))
		_libraries[model] = result
	return _libraries[model]


## Eenmalige bewegingen beginnen altijd opnieuw; een herhaling loopt door.
static func play(look: CharacterLook, clip: StringName, blend: float = 0.06, speed: float = 1.0) -> void:
	var player: AnimationPlayer = look._player
	player.speed_scale = speed
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	var path := "%s/%s" % [LIBRARY, clip]
	if player.assigned_animation == path:
		if player.get_animation(path).loop_mode != Animation.LOOP_NONE:
			return
		player.stop(true)
	player.play(path, blend)
	for item in look._clipboard:
		item.visible = true


## Terug naar gewoon staan of lopen, tenzij iets anders het al overnam.
static func finish(look: CharacterLook) -> void:
	if look._player.assigned_animation.begins_with(LIBRARY + "/"):
		look._start(look.action, 1.0, 0.18)


## Uitgangshouding: iets door de knieën, klembord half omhoog, potlood als dolk.
static func _ready_pose() -> Dictionary:
	return {
		"hop": Vector3(0, -0.05, 0), "spine": Vector3(-8, 0, 0), "head": Vector3(4, 0, 0),
		"hand_l": Vector3(-0.2, 1.22, -0.3), "elbow_l": Vector3(-0.8, -1, 0.4),
		"fingers_l": Vector3(0.5, 0.6, -0.5), "palm_l": Vector3(0.1, 0.5, -1), "curl_l": 0.4, "arm_l": 1.0,
		"hand_r": Vector3(0.28, 1.2, -0.2), "elbow_r": Vector3(1, -0.6, 0.6),
		"fingers_r": Vector3(0.9, 0.3, 0), "palm_r": Vector3(0, -0.3, -1), "curl_r": 1.0, "arm_r": 1.0,
		"foot_l": Vector3(-0.13, 0.03, 0.12), "knee_l": Vector3(-0.2, 0, -1), "toe_l": Vector3(-8, 12, 0),
		"foot_r": Vector3(0.13, 0.022, -0.1), "knee_r": Vector3(0.15, 0, -1), "toe_r": Vector3(0, -6, 0),
	}


## Diepe uitvalspas met het rechterbeen.
static func _lunging(depth: float = 1.0) -> Dictionary:
	return {
		"hop": Vector3(0, -0.13 * depth, -0.12 * depth),
		"foot_r": Vector3(0.12, 0.022, -0.46 * depth), "toe_r": Vector3(0, -4, 0),
		"foot_l": Vector3(-0.15, 0.07, 0.4 * depth), "toe_l": Vector3(-32, 14, 0),
	}


static func _with(extra: Dictionary, base: Dictionary = {}) -> Dictionary:
	return base.merged(extra, true)


static func _jab() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.12, {"hand_r": Vector3(0.36, 1.26, 0.16), "elbow_r": Vector3(0.8, -0.2, 1), "spine": Vector3(-4, -32, 0), "head": Vector3(2, 24, 0), "hop": Vector3(0, -0.07, 0.06)}],
		[STAB_HIT, _with({"hand_r": Vector3(0.0, 1.42, -0.62), "elbow_r": Vector3(1, -0.4, 0.2), "spine": Vector3(-14, 30, 0), "head": Vector3(6, -22, 0),
			"hand_l": Vector3(-0.42, 1.2, 0.0)}, _lunging())],
		[0.33, {}],
		[0.55, _ready_pose()],
	]


static func _swipe() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.13, {"hand_r": Vector3(0.6, 1.5, 0.02), "elbow_r": Vector3(1, 0.1, 0.8), "spine": Vector3(0, -42, 6), "head": Vector3(0, 32, 0), "palm_r": Vector3(-0.6, -0.2, -1)}],
		[STAB_HIT, _with({"hand_r": Vector3(0.1, 1.42, -0.6), "spine": Vector3(-10, 14, 0), "head": Vector3(4, -8, 0), "palm_r": Vector3(-1, -0.1, -0.5)}, _lunging(0.8))],
		[0.35, {"hand_r": Vector3(-0.36, 1.26, -0.4), "spine": Vector3(-12, 48, -6), "head": Vector3(4, -34, 0), "hand_l": Vector3(-0.5, 1.15, 0.1)}],
		[0.55, _ready_pose()],
	]


static func _under() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.13, {"hand_r": Vector3(0.34, 0.9, 0.24), "elbow_r": Vector3(0.6, 0.2, 1), "fingers_r": Vector3(0.6, -0.6, -0.5), "palm_r": Vector3(-0.2, 0.3, -1),
			"spine": Vector3(-26, -20, 0), "head": Vector3(18, 14, 0), "hop": Vector3(0, -0.2, 0.04)}],
		[STAB_HIT, _with({"hand_r": Vector3(0.06, 1.24, -0.6), "fingers_r": Vector3(0.6, 0.5, -0.4), "palm_r": Vector3(-0.2, 0.8, -1),
			"spine": Vector3(-2, 24, 0), "head": Vector3(0, -16, 0)}, _lunging(0.85))],
		[0.35, {"hand_r": Vector3(0.0, 1.62, -0.48), "spine": Vector3(8, 28, 0), "hop": Vector3(0, -0.04, -0.12)}],
		[0.55, _ready_pose()],
	]


static func _over() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.13, {"hand_r": Vector3(0.26, 1.88, 0.06), "elbow_r": Vector3(1, 0.4, 0.2), "spine": Vector3(12, -16, 0), "head": Vector3(-6, 12, 0), "hop": Vector3(0, 0.02, 0.05)}],
		[STAB_HIT, _with({"hand_r": Vector3(0.06, 1.42, -0.6), "palm_r": Vector3(0, -0.8, -0.8), "spine": Vector3(-24, 18, 0), "head": Vector3(12, -12, 0)}, _lunging(0.9))],
		[0.35, {"hand_r": Vector3(0.0, 1.1, -0.5), "spine": Vector3(-32, 24, 0)}],
		[0.55, _ready_pose()],
	]


## Backhand met het klembord.
static func _swat() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.22, {"hand_l": Vector3(0.28, 1.5, -0.12), "elbow_l": Vector3(-0.4, 0.3, -1), "fingers_l": Vector3(1, 0.3, 0.2), "palm_l": Vector3(0, 0.2, -1), "curl_l": 0.7,
			"hand_r": Vector3(0.4, 1.1, 0.1), "spine": Vector3(-4, -46, 0), "head": Vector3(0, 34, 0), "hop": Vector3(0, -0.06, 0.05)}],
		[SWAT_HIT, _with({"hand_l": Vector3(-0.1, 1.48, -0.58), "fingers_l": Vector3(0.3, 0.3, -1), "palm_l": Vector3(-1, 0, -0.3), "spine": Vector3(-10, 24, 0), "head": Vector3(2, -14, 0)}, _lunging(0.8))],
		[0.52, {"hand_l": Vector3(-0.58, 1.4, -0.12), "fingers_l": Vector3(-0.8, 0.3, -0.5), "spine": Vector3(-6, 52, 0), "head": Vector3(2, -34, 0)}],
		[0.8, _ready_pose()],
	]


## Met twee handen boven het hoofd, en dan plat naar beneden.
static func _slam() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.24, {"hand_l": Vector3(-0.1, 1.74, 0.02), "elbow_l": Vector3(-1, 0.1, -0.3), "fingers_l": Vector3(0.2, 1, 0.5), "palm_l": Vector3(0, 0.3, -1), "curl_l": 0.6,
			"hand_r": Vector3(0.16, 1.72, 0.0), "elbow_r": Vector3(1, 0.1, -0.3), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hop": Vector3(0, 0.05, 0.04)}],
		[SWAT_HIT, _with({"hand_l": Vector3(-0.08, 1.4, -0.56), "fingers_l": Vector3(0.1, -0.1, -1), "palm_l": Vector3(0, -1, 0),
			"hand_r": Vector3(0.2, 1.3, -0.46), "spine": Vector3(-28, 0, 0), "head": Vector3(10, 0, 0)}, _lunging(0.8))],
		[0.5, {}],
		[0.8, _ready_pose()],
	]


static func _aiming() -> Dictionary:
	return {
		"spine": Vector3(4, -34, 0), "head": Vector3(0, 30, 0),
		"hand_l": Vector3(-0.06, 1.36, -0.52), "elbow_l": Vector3(-1, -0.5, 0), "fingers_l": Vector3(0.4, 0.2, -1), "palm_l": Vector3(0.6, 0.4, 0), "curl_l": 0.2, "arm_l": 1.0,
		"hand_r": Vector3(0.34, 1.68, 0.1), "elbow_r": Vector3(1, 0, 0.5), "fingers_r": Vector3(0.6, 0.7, -0.2), "palm_r": Vector3(0, -0.3, -1), "curl_r": 0.8, "arm_r": 1.0,
	}


static func _throwing() -> Array:
	var start := _with(_aiming(), _ready_pose())
	return [
		[0.0, start],
		[0.1, _with({"hand_r": Vector3(0.02, 1.52, -0.62), "elbow_r": Vector3(1, 0.1, 0), "spine": Vector3(-20, 34, 0), "head": Vector3(8, -28, 0),
			"hand_l": Vector3(-0.42, 1.15, 0.05), "curl_r": 0.1}, _lunging(0.75))],
		[0.22, {"hand_r": Vector3(-0.2, 1.15, -0.45), "spine": Vector3(-28, 42, 0)}],
		[0.45, _ready_pose()],
	]


## Het klembord rechtop voor het gezicht, met de bovenrand net onder de ogen.
static func _guarding() -> Dictionary:
	return {
		"spine": Vector3(-14, 0, 0), "head": Vector3(8, 0, 0), "hop": Vector3(0, -0.06, 0),
		"hand_l": Vector3(-0.1, 1.5, -0.42), "elbow_l": Vector3(-1, -0.7, 0.1), "fingers_l": Vector3(0.55, 0.8, 0), "palm_l": Vector3(0, 0.1, -1), "curl_l": 0.3, "arm_l": 1.0,
		"hand_r": Vector3(0.16, 1.44, -0.3), "elbow_r": Vector3(1, -0.7, 0.1), "fingers_r": Vector3(-0.3, 1, 0), "palm_r": Vector3(0, 0.1, -1), "curl_r": 0.4, "arm_r": 1.0,
	}


static func _flinch(side: float) -> Array:
	return [
		[0.0, _ready_pose()],
		[0.08, {"spine": Vector3(20, 26 * side, 10 * side), "head": Vector3(22, 30 * side, 12 * side), "hop": Vector3(0.03 * side, -0.05, 0.1),
			"hand_l": Vector3(-0.36, 1.32, -0.28), "hand_r": Vector3(0.38, 1.34, -0.26), "foot_l": Vector3(-0.15, 0.022, 0.3)}],
		[0.35, _ready_pose()],
	]


## Achteruit struikelen, armen alle kanten op.
static func _stumble() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.12, {"spine": Vector3(26, -14, 0), "head": Vector3(-26, 0, 0), "hop": Vector3(0, -0.1, 0.12), "foot_l": Vector3(-0.16, 0.022, 0.4),
			"hand_l": Vector3(-0.6, 1.5, -0.1), "elbow_l": Vector3(-0.4, -1, 0.4), "hand_r": Vector3(0.58, 1.6, -0.05), "elbow_r": Vector3(0.4, -1, 0.4), "curl_r": 0.5}],
		[0.3, {"spine": Vector3(8, 18, 8), "foot_r": Vector3(0.18, 0.022, 0.45), "hand_l": Vector3(-0.55, 1.15, -0.3), "hand_r": Vector3(0.6, 1.3, -0.25)}],
		[0.48, {"spine": Vector3(-24, 0, 0), "head": Vector3(6, 0, 0), "hop": Vector3(0, -0.16, 0), "hand_l": Vector3(-0.4, 1.05, -0.35), "hand_r": Vector3(0.4, 1.05, -0.35)}],
		[0.75, _ready_pose()],
	]


## Zo klein mogelijk. Het rollen zelf doet Fight door het hele lichaam te draaien.
static func _tuck() -> Array:
	var ball := {
		"hips": Vector3(0, 0.42, 0.1), "lean": Vector3(-30, 0, 0), "spine": Vector3(-60, 0, 0), "head": Vector3(-35, 0, 0),
		"foot_l": Vector3(-0.12, 0.2, -0.12), "foot_r": Vector3(0.12, 0.16, -0.06),
		"knee_l": Vector3(-0.2, 0.5, -1), "knee_r": Vector3(0.2, 0.5, -1), "toe_l": Vector3(-20, 0, 0), "toe_r": Vector3(-20, 0, 0),
		"hand_l": Vector3(-0.16, 1.05, -0.34), "elbow_l": Vector3(-1, -0.4, 0), "fingers_l": Vector3(0.6, 0.2, -0.4), "palm_l": Vector3(0, 0, 1), "curl_l": 0.5, "arm_l": 1.0,
		"hand_r": Vector3(0.18, 1.02, -0.32), "elbow_r": Vector3(1, -0.4, 0), "fingers_r": Vector3(-0.6, 0.2, -0.4), "palm_r": Vector3(0, 0, 1), "curl_r": 0.8, "arm_r": 1.0,
	}
	return [[0.0, ball], [0.4, ball]]


## Zijsprong: benen onder hem vandaan, klembord tegen zich aan.
static func _hop() -> Array:
	return [
		[0.0, _ready_pose()],
		[0.1, {"hop": Vector3(0, 0.1, 0), "foot_l": Vector3(-0.3, 0.2, 0.1), "foot_r": Vector3(0.24, 0.12, -0.05), "spine": Vector3(-20, 0, 14),
			"hand_l": Vector3(-0.1, 1.2, -0.3), "hand_r": Vector3(0.62, 1.5, -0.05), "elbow_r": Vector3(0.4, -1, 0.3), "curl_r": 0.6}],
		[0.26, {"hop": Vector3(0, -0.14, 0), "foot_l": Vector3(-0.34, 0.022, 0.08), "foot_r": Vector3(0.3, 0.022, -0.1), "spine": Vector3(-26, 0, -16),
			"hand_r": Vector3(0.6, 1.25, 0.05)}],
		[0.4, _ready_pose()],
	]
