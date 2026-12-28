class_name OfficeClips
extends RefCounted
## Maakt de animaties voor CharacterLook: een deel komt uit het modelbestand, de
## rest wordt hier uit sleutelhoudingen berekend. Eén bibliotheek per model.
##
## Houdingen staan in meters voor iemand met lengtefactor 1 (zie PoseRig).
## Een sleutel erft alles wat hij niet noemt van de vorige. Handen staan in de
## ruimte van de borst (in rusthouding), tenzij de clip "room": true heeft.

const FRAME := 1.0 / 20.0

## Uit het bestand: naam in de bibliotheek -> [naam in het bestand, herhalen].
const IMPORTED: Dictionary = {
	&"idle": ["Idle_Neutral", true],
	&"walk": ["Walk", true],
	&"run": ["Run", true],
	&"interact": ["Interact", false],
}

## Klembord op de onderarm, potlood in de aanslag.
const HOLD_BOARD: Dictionary = {
	"hand_l": Vector3(-0.12, 1.08, -0.31), "elbow_l": Vector3(-0.5, -1, 0.5),
	"fingers_l": Vector3(0.35, 0.15, -1), "palm_l": Vector3(0, 1, 0.55), "curl_l": 0.15, "arm_l": 1.0,
}
const HOLD_PENCIL: Dictionary = {
	"hand_r": Vector3(0.13, 1.17, -0.34), "elbow_r": Vector3(0.8, -1, 0.4),
	"fingers_r": Vector3(-0.75, -0.25, -0.6), "palm_r": Vector3(-0.3, -1, 0.1), "curl_r": 0.55, "arm_r": 1.0,
}

const SEATED: Dictionary = {
	"hips": Vector3(0, 0.565, 0.03), "lean": Vector3(4, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3.ZERO,
	"foot_l": Vector3(-0.14, 0.022, -0.42), "foot_r": Vector3(0.14, 0.022, -0.40),
	"knee_l": Vector3(-0.15, 1, -1), "knee_r": Vector3(0.15, 1, -1),
	"toe_l": Vector3(0, 8, 0), "toe_r": Vector3(0, -8, 0),
	"hand_l": Vector3(-0.13, 0.665, -0.27), "hand_r": Vector3(0.13, 0.665, -0.27),
	"elbow_l": Vector3(-0.6, -0.4, 1), "elbow_r": Vector3(0.6, -0.4, 1),
	"fingers_l": Vector3(0.15, -0.12, -1), "fingers_r": Vector3(-0.15, -0.12, -1),
	"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0),
	"curl_l": 0.15, "curl_r": 0.15, "arm_l": 1.0, "arm_r": 1.0,
}

const STANDING: Dictionary = {
	"hips": Vector3(0, 0.885, 0.03), "lean": Vector3.ZERO, "spine": Vector3.ZERO, "head": Vector3.ZERO,
	"foot_l": Vector3(-0.12, 0.022, 0.02), "foot_r": Vector3(0.12, 0.022, 0.02),
	"knee_l": Vector3(-0.1, 0, -1), "knee_r": Vector3(0.1, 0, -1),
	"toe_l": Vector3(0, 8, 0), "toe_r": Vector3(0, -8, 0),
	"hand_l": Vector3(-0.27, 0.99, -0.06), "hand_r": Vector3(0.27, 0.99, -0.06),
	"elbow_l": Vector3(-0.4, 0, 1), "elbow_r": Vector3(0.4, 0, 1),
	"fingers_l": Vector3(0, -1, -0.15), "fingers_r": Vector3(0, -1, -0.15),
	"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0),
	"curl_l": 0.2, "curl_r": 0.2, "arm_l": 1.0, "arm_r": 1.0,
}

static var _libraries: Dictionary = {}
static var _lying: Dictionary = {}


static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		_libraries[model] = _build(model)
	return _libraries[model]


## Waar heupen, hoofd en voeten liggen aan het eind van DEAD, voor lengtefactor 1.
static func lying(model: StringName) -> Dictionary:
	if not _lying.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var dead := library(model).get_animation(&"dead")
		rig.sample(dead, dead.length)
		var feet := (rig.pose_of(rig.bone("Foot.L")).origin + rig.pose_of(rig.bone("Foot.R")).origin) / 2.0
		_lying[model] = {"hips": rig.pose_of(rig.bone("Hips")).origin, "head": rig.pose_of(rig.bone("Head")).origin, "feet": feet}
	return _lying[model]


static func _build(model: StringName) -> AnimationLibrary:
	var result := AnimationLibrary.new()
	for id: StringName in IMPORTED:
		var copy: Animation = CharacterParts.animation(model, IMPORTED[id][0]).duplicate()
		copy.loop_mode = Animation.LOOP_LINEAR if IMPORTED[id][1] else Animation.LOOP_NONE
		result.add_animation(id, copy)
	var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
	var clips := _clips().merged(GestureClips.clips())
	for id: StringName in clips:
		result.add_animation(id, _bake(rig, model, clips[id]))
	return result


static func _clips() -> Dictionary:
	return {
		&"idle_clipboard": {"base": "Idle_Neutral", "loops": true, "length": 5.0, "keys": _writing()},
		&"walk_clipboard": {"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, HOLD_BOARD]]},
		&"hurry": {"base": "Walk", "loops": true, "length": 1.3333, "keys": _hurrying(false)},
		&"hurry_clipboard": {"base": "Walk", "loops": true, "length": 1.3333, "keys": _hurrying(true)},
		&"run_clipboard": {"base": "Run", "loops": true, "length": 0.8, "keys": [[0.0, HOLD_BOARD]]},
		&"interact_clipboard": {"base": "Interact", "length": 1.2667, "keys": [[0.0, HOLD_BOARD]]},
		&"sit": {"room": true, "loops": true, "length": 4.0, "keys": [
			[0.0, SEATED],
			[2.0, {"spine": Vector3(-8, 0, 0), "head": Vector3(-3, 6, 0)}],
			[4.0, SEATED],
		]},
		&"type": {"room": true, "loops": true, "length": 3.2, "keys": _typing()},
		&"talk": {"base": "Idle_Neutral", "loops": true, "length": 5.0, "keys": _talking()},
		&"drink": {"base": "Idle_Neutral", "loops": true, "length": 6.6667, "keys": _drinking()},
		&"repair": {"base": "Idle_Neutral", "loops": true, "length": 4.0, "keys": _repairing(false)},
		&"repair_high": {"base": "Idle_Neutral", "loops": true, "length": 4.0, "keys": _repairing(true)},
		&"startle": {"base": "Idle_Neutral", "length": 1.1, "keys": _startling()},
		&"slip": {"length": 3.2, "keys": _slipping()},
		# Hoofd iets op, anders zakt het door de vloer.
		&"dead": {"base": "Death", "length": 1.0667, "keys": [
			[0.0, {"head": Vector3.ZERO}], [0.55, {}], [0.8, {"head": Vector3(-16, 0, 0)}]]},
		&"dead_seated": {"room": true, "length": 0.9, "keys": [
			[0.0, SEATED],
			[0.45, {"lean": Vector3(-14, 0, 0), "spine": Vector3(-52, 0, 6), "head": Vector3(-30, 25, 8),
				"hand_l": Vector3(-0.27, 0.36, -0.25), "hand_r": Vector3(0.27, 0.34, -0.23),
				"fingers_l": Vector3(0, -1, -0.1), "fingers_r": Vector3(0, -1, -0.1),
				"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0)}],
			[0.6, {"spine": Vector3(-48, 0, 6), "head": Vector3(-24, 25, 8)}],
			[0.9, {"spine": Vector3(-53, 0, 6), "head": Vector3(-32, 25, 8)}],
		]},
	}


## Snelwandelen: iets voorover, ellebogen gebogen, armen pompen, heupen draaien mee.
static func _hurrying(has_board: bool) -> Array:
	var bent := {"curl_l": 0.7, "curl_r": 0.7, "arm_l": 1.0, "arm_r": 1.0,
		"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0),
		"elbow_l": Vector3(-0.5, -0.3, 1), "elbow_r": Vector3(0.5, -0.3, 1),
		"head": Vector3(5, 0, 0)}
	var ahead := Vector3(-0.17, 1.2, -0.3)
	var behind := Vector3(-0.27, 1.02, 0.02)
	var mirror := Vector3(-1, 1, 1)
	var left_ahead := bent.merged({"spine": Vector3(-9, -9, 0),
		"hand_l": ahead, "fingers_l": Vector3(0.3, 0.5, -1),
		"hand_r": behind * mirror, "fingers_r": Vector3(0, -0.4, -1)})
	var right_ahead := bent.merged({"spine": Vector3(-9, 9, 0),
		"hand_l": behind, "fingers_l": Vector3(0, -0.4, -1),
		"hand_r": ahead * mirror, "fingers_r": Vector3(-0.3, 0.5, -1)})
	if has_board:
		left_ahead.merge(HOLD_BOARD, true)
		right_ahead.merge(HOLD_BOARD, true)
	return [[0.0, right_ahead], [0.6667, left_ahead], [1.3333, right_ahead]]


static func _writing() -> Array:
	var start := HOLD_BOARD.merged(HOLD_PENCIL)
	start["head"] = Vector3(-14, 6, 0)
	var keys: Array = [[0.0, start]]
	# Een paar krabbels, dan opkijken.
	for i in 6:
		keys.append([0.3 + i * 0.3, {"hand_r": Vector3(0.13 + 0.025 * (i % 2), 1.165 + 0.012 * (i % 2), -0.33 - 0.01 * i)}])
	keys.append([2.6, {"head": Vector3(0, -12, 0), "hand_r": Vector3(0.17, 1.12, -0.31)}])
	keys.append([4.0, {"head": Vector3(0, 10, 0)}])
	keys.append([5.0, start])
	return keys


static func _typing() -> Array:
	var start := SEATED.duplicate()
	start.merge({
		"lean": Vector3(0, 0, 0), "spine": Vector3(-10, 0, 0), "head": Vector3(-6, 0, 0),
		"hand_l": Vector3(-0.12, 0.80, -0.33), "hand_r": Vector3(0.12, 0.80, -0.33),
		"elbow_l": Vector3(-0.7, -1, 0.6), "elbow_r": Vector3(0.7, -1, 0.6),
		"fingers_l": Vector3(0.12, -0.12, -1), "fingers_r": Vector3(-0.12, -0.12, -1),
		"curl_l": 0.28, "curl_r": 0.28,
	}, true)
	var keys: Array = [[0.0, start]]
	var beats := 20
	for i in range(1, beats):
		var left := i % 2 == 0
		var reach := 0.02 * sin(i * 2.4)
		var step := {
			"hand_l": Vector3(-0.12 + reach, 0.822 if left else 0.792, -0.33 - reach * 0.5),
			"hand_r": Vector3(0.12 + reach, 0.792 if left else 0.822, -0.33 + reach * 0.5),
			"curl_l": 0.18 if left else 0.34, "curl_r": 0.34 if left else 0.18,
		}
		if i == 6:
			step["head"] = Vector3(-14, 4, 0)
		if i == 12:
			step["head"] = Vector3(-2, -5, 0)
		keys.append([3.2 * i / beats, step])
	keys.append([3.2, start])
	return keys


static func _talking() -> Array:
	var start := {
		"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.2, "curl_r": 0.2,
		"spine": Vector3.ZERO, "head": Vector3.ZERO,
		"hand_l": Vector3(-0.17, 1.08, -0.27), "hand_r": Vector3(0.17, 1.08, -0.27),
		"elbow_l": Vector3(-0.8, -1, 0.4), "elbow_r": Vector3(0.8, -1, 0.4),
		"fingers_l": Vector3(0.3, 0.2, -1), "fingers_r": Vector3(-0.3, 0.2, -1),
		"palm_l": Vector3(1, 0.4, 0), "palm_r": Vector3(-1, 0.4, 0),
	}
	return [
		[0.0, start],
		[0.5, {"hand_r": Vector3(0.31, 1.2, -0.31), "fingers_r": Vector3(0.45, 0.35, -1), "palm_r": Vector3(-0.3, 1, 0), "head": Vector3(3, -8, 0)}],
		[0.9, {"hand_r": Vector3(0.30, 1.14, -0.33)}],
		[1.2, {"hand_r": Vector3(0.32, 1.22, -0.31), "spine": Vector3(-3, -5, 0)}],
		[1.8, {"hand_r": Vector3(0.18, 1.08, -0.28), "fingers_r": Vector3(-0.3, 0.2, -1), "palm_r": Vector3(-1, 0.4, 0), "head": Vector3(-5, 0, 3)}],
		[2.3, {"hand_l": Vector3(-0.33, 1.22, -0.28), "fingers_l": Vector3(-0.5, 0.5, -1), "palm_l": Vector3(0.3, 1, 0), "spine": Vector3(0, 5, 0)}],
		[2.8, {"hand_l": Vector3(-0.30, 1.14, -0.32), "hand_r": Vector3(0.31, 1.18, -0.3), "fingers_r": Vector3(0.5, 0.4, -1), "palm_r": Vector3(-0.3, 1, 0), "head": Vector3(4, 8, -3)}],
		[3.3, {"hand_l": Vector3(-0.34, 1.21, -0.29), "hand_r": Vector3(0.34, 1.23, -0.27)}],
		[3.9, {"hand_l": Vector3(-0.34, 1.19, -0.29), "hand_r": Vector3(0.34, 1.21, -0.27), "head": Vector3(0, 0, 0)}],
		[4.5, start],
		[5.0, start],
	]


static func _drinking() -> Array:
	var start := {
		"arm_r": 1.0, "curl_r": 0.62, "head": Vector3.ZERO, "spine": Vector3.ZERO,
		"hand_r": Vector3(0.20, 1.10, -0.25), "elbow_r": Vector3(0.7, -1, 0.5),
		"fingers_r": Vector3(-0.45, 0.05, -1), "palm_r": Vector3(-1, 0, 0.45),
	}
	var sip := {
		"hand_r": Vector3(0.115, 1.455, -0.235), "elbow_r": Vector3(1, -0.7, -0.1),
		"fingers_r": Vector3(-0.8, 0.35, -0.55), "palm_r": Vector3(-0.55, 0.1, 0.85),
		"head": Vector3(4, 0, 0),
	}
	return [
		[0.0, start],
		[1.6, {"head": Vector3(0, -14, 0)}],
		[2.6, start],
		[3.4, sip],
		[3.8, {"head": Vector3(14, 0, 0), "fingers_r": Vector3(-0.8, 0.5, -0.35), "hand_r": Vector3(0.115, 1.475, -0.225)}],
		[4.4, {"head": Vector3(15, 0, 0)}],
		[4.8, sip],
		[5.6, start],
		[6.6667, start],
	]


## Links houdt vast, rechts draait een paar slagen. Dan even kijken en verder.
static func _repairing(high: bool) -> Array:
	var lift := Vector3(0, 0.62, 0.12) if high else Vector3.ZERO
	var up := 1.0 if high else 0.15
	var ahead := -0.35 if high else -1.0
	var near := {
		"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.45, "curl_r": 0.85,
		"spine": Vector3(5, 0, 0) if high else Vector3(-14, 0, 0),
		"head": Vector3(24, 0, 0) if high else Vector3(-12, 0, 0),
		"hand_l": Vector3(-0.13, 1.16, -0.38) + lift, "hand_r": Vector3(0.10, 1.24, -0.37) + lift,
		"elbow_l": Vector3(-1, -0.7, 0.3), "elbow_r": Vector3(1, -0.7, 0.3),
		"fingers_l": Vector3(0.3, up, ahead), "fingers_r": Vector3(-0.5, up, ahead),
		"palm_l": Vector3(1, 0.2, 0), "palm_r": Vector3(-1, 0.2, 0),
	}
	var turned := {"hand_r": Vector3(0.17, 1.11, -0.35) + lift, "palm_r": Vector3(-0.4, 1, 0)}
	var keys: Array = [[0.0, near]]
	for i in 3:
		keys.append([0.35 + i * 0.8, turned])
		keys.append([0.8 + i * 0.8, {"hand_r": near["hand_r"], "palm_r": near["palm_r"]}])
	keys.append([3.0, {"head": near["head"] + Vector3(0, 0, 14), "hand_r": Vector3(0.22, 1.12, -0.3) + lift}])
	keys.append([3.6, {"head": near["head"] + Vector3(0, 0, -8)}])
	keys.append([4.0, near])
	return keys


static func _startling() -> Array:
	var up := {
		"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.0, "curl_r": 0.0,
		"hand_l": Vector3(-0.24, 1.42, -0.30), "hand_r": Vector3(0.24, 1.44, -0.29),
		"elbow_l": Vector3(-1, -0.8, 0.2), "elbow_r": Vector3(1, -0.8, 0.2),
		"fingers_l": Vector3(-0.25, 1, -0.1), "fingers_r": Vector3(0.25, 1, -0.1),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1),
		"spine": Vector3(14, 0, 0), "head": Vector3(6, 0, 0), "hop": Vector3(0, 0.07, 0.05),
	}
	var calm := up.merged({"arm_l": 0.0, "arm_r": 0.0, "spine": Vector3.ZERO, "head": Vector3.ZERO, "hop": Vector3.ZERO,
		"curl_l": 0.2, "curl_r": 0.2}, true)
	return [
		[0.0, calm],
		[0.12, up],
		[0.24, {"hop": Vector3(0, -0.035, 0.05), "spine": Vector3(9, 0, 0)}],
		[0.34, {"hop": Vector3(0, 0, 0.04)}],
		[0.65, {"spine": Vector3(5, 4, 0), "head": Vector3(-4, 10, 0)}],
		[1.1, calm],
	]


## Voeten schieten weg, plat op de rug, even liggen, overeind krabbelen.
static func _slipping() -> Array:
	var flat := {
		"hips": Vector3(0, 0.12, 0.05), "lean": Vector3(88, 0, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-4, 0, 0),
		"foot_l": Vector3(-0.16, 0.12, -0.78), "foot_r": Vector3(0.18, 0.12, -0.70),
		"knee_l": Vector3(-0.3, 1, -0.2), "knee_r": Vector3(0.3, 1, -0.2),
		"toe_l": Vector3(70, 15, 0), "toe_r": Vector3(65, -15, 0),
		"hand_l": Vector3(-0.42, 1.25, -0.01), "hand_r": Vector3(0.42, 1.36, -0.01),
		"elbow_l": Vector3(0, 1, 0.3), "elbow_r": Vector3(0, 1, 0.3),
		"fingers_l": Vector3(-1, -0.3, 0), "fingers_r": Vector3(1, 0.2, 0),
		"palm_l": Vector3(0, 0, 1), "palm_r": Vector3(0, 0, 1), "curl_l": 0.15, "curl_r": 0.15,
	}
	return [
		[0.0, STANDING],
		[0.16, {
			"hips": Vector3(0, 0.90, -0.04), "lean": Vector3(24, 0, 0), "spine": Vector3(-10, 0, 0), "head": Vector3(-14, 0, 0),
			"foot_l": Vector3(-0.14, 0.16, -0.45), "foot_r": Vector3(0.13, 0.05, -0.30),
			"knee_l": Vector3(-0.1, 1, -0.6), "knee_r": Vector3(0.1, 1, -0.6),
			"toe_l": Vector3(30, 8, 0), "toe_r": Vector3(18, -8, 0),
			"hand_l": Vector3(-0.45, 1.55, -0.2), "hand_r": Vector3(0.45, 1.6, -0.15),
			"fingers_l": Vector3(-0.8, 0.8, -0.3), "fingers_r": Vector3(0.8, 0.8, -0.3),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0}],
		[0.34, {
			"hips": Vector3(0, 0.62, 0.0), "lean": Vector3(68, 0, 0), "spine": Vector3(-22, 0, 0), "head": Vector3(-22, 0, 0),
			"foot_l": Vector3(-0.17, 1.0, -0.62), "foot_r": Vector3(0.19, 0.78, -0.72),
			"knee_l": Vector3(-0.2, 1, -0.3), "knee_r": Vector3(0.2, 1, -0.3),
			"toe_l": Vector3(85, 8, 0), "toe_r": Vector3(75, -8, 0),
			"hand_l": Vector3(-0.42, 1.68, -0.1), "hand_r": Vector3(0.44, 1.62, -0.12),
			"palm_l": Vector3(-0.6, -0.7, 0.1), "palm_r": Vector3(0.6, -0.7, 0.1)}],
		[0.5, flat.merged({
			"head": Vector3(6, 0, 0),
			"foot_l": Vector3(-0.17, 0.62, -0.62), "foot_r": Vector3(0.19, 0.5, -0.68),
			"toe_l": Vector3(80, 8, 0), "toe_r": Vector3(75, -8, 0)}, true)],
		[0.62, {"hips": Vector3(0, 0.16, 0.05), "foot_l": Vector3(-0.17, 0.24, -0.76), "foot_r": Vector3(0.19, 0.16, -0.75)}],
		[0.74, flat],
		[1.4, flat.merged({"head": Vector3(-14, 8, 0)}, true)],
		# Overeind komen, steunend op de handen.
		[1.85, {
			"hips": Vector3(0, 0.115, 0.05), "lean": Vector3(30, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-10, -6, 0),
			"foot_l": Vector3(-0.15, 0.022, -0.42), "foot_r": Vector3(0.16, 0.022, -0.36),
			"knee_l": Vector3(-0.2, 1, -0.6), "knee_r": Vector3(0.2, 1, -0.6),
			"toe_l": Vector3(4, 10, 0), "toe_r": Vector3(4, -10, 0),
			"hand_l": Vector3(-0.32, 1.02, 0.1), "hand_r": Vector3(0.32, 1.02, 0.1),
			"fingers_l": Vector3(-0.6, -0.8, 0.3), "fingers_r": Vector3(0.6, -0.8, 0.3)}],
		[2.3, {
			"hips": Vector3(0, 0.34, -0.10), "lean": Vector3(-24, 0, 0), "spine": Vector3(-26, 0, 0), "head": Vector3(16, 0, 0),
			"foot_l": Vector3(-0.14, 0.022, -0.22), "foot_r": Vector3(0.15, 0.022, -0.16),
			"knee_l": Vector3(-0.3, 0.3, -1), "knee_r": Vector3(0.3, 0.3, -1),
			"toe_l": Vector3(0, 10, 0), "toe_r": Vector3(0, -10, 0),
			"hand_l": Vector3(-0.2, 1.06, -0.3), "hand_r": Vector3(0.22, 1.08, -0.3),
			"elbow_l": Vector3(-0.6, 0, 1), "elbow_r": Vector3(0.6, 0, 1),
			"fingers_l": Vector3(0, -0.8, -0.6), "fingers_r": Vector3(0, -0.8, -0.6),
			"palm_l": Vector3(0, -0.6, 0.8), "palm_r": Vector3(0, -0.6, 0.8)}],
		[2.8, STANDING.merged({"foot_l": Vector3(-0.14, 0.022, -0.12), "foot_r": Vector3(0.15, 0.022, -0.06),
			"hips": Vector3(0, 0.86, -0.05), "spine": Vector3(-8, 0, 0), "head": Vector3(-6, 10, 0)}, true)],
		[3.2, STANDING.merged({"foot_l": Vector3(-0.14, 0.022, -0.05)}, true)],
	]


static func _bake(rig: PoseRig, model: StringName, clip: Dictionary) -> Animation:
	var template := CharacterParts.animation(model, "Idle")
	var base := CharacterParts.animation(model, clip.get("base", "Idle_Neutral"))
	var length: float = clip["length"]
	var loops: bool = clip.get("loops", false)
	var result := rig.start_animation(template, length, loops)
	var keys := _filled(clip["keys"])
	var count := ceili(length / FRAME)
	for i in count + 1:
		var time := length * i / count
		# Bij een herhaling is het laatste beeld het eerste van de volgende ronde.
		var base_time := minf(time, base.length)
		if loops:
			base_time = 0.0 if i == count else fmod(time, base.length)
		rig.sample(base, base_time)
		_apply(rig, _at(keys, time), clip.get("room", false))
		rig.write_key(result, time)
	return result


static func _apply(rig: PoseRig, pose: Dictionary, room: bool) -> void:
	if pose.has("hips"):
		rig.place_body(pose["hips"], pose["lean"])
	if pose.has("hop"):
		var body := rig.bone("Body")
		var feet: Array[Transform3D] = [rig.pose_of(rig.bone("Foot.L")), rig.pose_of(rig.bone("Foot.R"))]
		var lift := maxf(pose["hop"].y, 0.0) * Vector3.UP
		rig.set_pose(body, rig.pose_of(body).translated(pose["hop"]))
		rig.place_foot("L", feet[0].origin + lift, Vector3.FORWARD, Vector3.ZERO)
		rig.place_foot("R", feet[1].origin + lift, Vector3.FORWARD, Vector3.ZERO)
	if pose.has("spine"):
		rig.bend_spine(pose["spine"])
	if pose.has("head"):
		rig.turn("Neck", pose["head"] * 0.4)
		rig.turn("Head", pose["head"] * 0.6)
	for side: String in ["L", "R"]:
		var end := "_" + side.to_lower()
		if pose.has("foot" + end):
			rig.place_foot(side, pose["foot" + end], pose["knee" + end], pose["toe" + end])
		if pose.has("hand" + end):
			var space := Transform3D.IDENTITY if room else rig.moved("Chest")
			rig.place_hand(side, space * pose["hand" + end], space.basis * pose["elbow" + end],
					space.basis * pose["fingers" + end], space.basis * pose["palm" + end], pose["arm" + end])
			rig.curl_fingers(side, pose["curl" + end])


## Vult weggelaten waarden aan vanuit de vorige sleutel.
static func _filled(keys: Array) -> Array:
	var result: Array = []
	var current: Dictionary = {}
	for key: Array in keys:
		current = current.merged(key[1], true)
		result.append([key[0], current])
	return result


static func _at(keys: Array, time: float) -> Dictionary:
	var next := 0
	while next < keys.size() and keys[next][0] < time:
		next += 1
	if next == 0:
		return keys[0][1]
	if next == keys.size():
		return keys[-1][1]
	var from: Array = keys[next - 1]
	var to: Array = keys[next]
	var weight := smoothstep(0.0, 1.0, inverse_lerp(from[0], to[0], time))
	var result: Dictionary = {}
	for id: String in from[1]:
		result[id] = lerp(from[1][id], to[1][id], weight)
	return result
