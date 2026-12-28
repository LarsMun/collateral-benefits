class_name GestureClips
extends RefCounted
## Tussengebaren en wankelen, in de notatie van OfficeClips. Van een gebaar
## gebruikt BodyLanguage alleen romp, hoofd en armen.

const IDS: Array[StringName] = [&"gesture_scratch", &"gesture_watch", &"gesture_stretch", &"gesture_neck"]
## Wankelen naar vier kanten, gezien vanuit het personage.
const STAGGERS: Dictionary[StringName, Vector3] = {
	&"stagger_back": Vector3.BACK,
	&"stagger_front": Vector3.FORWARD,
	&"stagger_left": Vector3.LEFT,
	&"stagger_right": Vector3.RIGHT,
}


static func clips() -> Dictionary:
	var result := {
		&"gesture_scratch": {"base": "Idle_Neutral", "length": 2.2, "keys": _scratching()},
		&"gesture_watch": {"base": "Idle_Neutral", "length": 2.4, "keys": _checking_watch()},
		&"gesture_stretch": {"base": "Idle_Neutral", "length": 2.6, "keys": _stretching()},
		&"gesture_neck": {"base": "Idle_Neutral", "length": 2.4, "keys": _rubbing_neck()},
	}
	for id in STAGGERS:
		result[id] = {"room": true, "length": 0.85, "keys": _staggering(STAGGERS[id])}
	return result


## Welke kant hij op wankelt bij deze richting (in zijn eigen assen).
static func stagger_for(local: Vector3) -> StringName:
	var best: StringName = &"stagger_back"
	for id in STAGGERS:
		if STAGGERS[id].dot(local) > STAGGERS[best].dot(local):
			best = id
	return best


static func _scratching() -> Array:
	var up := {"arm_r": 1.0, "curl_r": 0.5, "hand_r": Vector3(0.13, 1.66, -0.1), "elbow_r": Vector3(1, -0.3, -0.3),
		"fingers_r": Vector3(-0.7, 0.7, 0.2), "palm_r": Vector3(-1, -0.4, 0), "head": Vector3(-6, 0, -10), "spine": Vector3.ZERO}
	var keys: Array = [[0.0, up]]
	for i in 6:
		keys.append([0.5 + i * 0.18, {"hand_r": Vector3(0.13 + 0.02 * (i % 2), 1.66 + 0.03 * (i % 2), -0.1), "curl_r": 0.35 + 0.35 * (i % 2)}])
	keys.append([2.2, up])
	return keys


static func _checking_watch() -> Array:
	var up := {"arm_l": 1.0, "curl_l": 0.6, "hand_l": Vector3(0.05, 1.24, -0.32), "elbow_l": Vector3(-1, -0.4, -0.2),
		"fingers_l": Vector3(1, 0.05, -0.1), "palm_l": Vector3(0, -0.8, 0.5), "head": Vector3(-24, 5, 0), "spine": Vector3(-4, 0, 0)}
	return [[0.0, up], [1.3, up], [1.6, {"head": Vector3(6, -12, 0)}], [2.4, up]]


static func _stretching() -> Array:
	var up := {"arm_l": 1.0, "arm_r": 1.0, "curl_l": 0.7, "curl_r": 0.7,
		"hand_l": Vector3(-0.3, 1.78, 0.05), "hand_r": Vector3(0.3, 1.78, 0.05),
		"elbow_l": Vector3(-1, 0.1, 0.2), "elbow_r": Vector3(1, 0.1, 0.2),
		"fingers_l": Vector3(0.2, 1, 0.1), "fingers_r": Vector3(-0.2, 1, 0.1),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "spine": Vector3(10, 0, 0), "head": Vector3(12, 0, 0)}
	return [[0.0, up], [1.1, {"hand_l": Vector3(-0.36, 1.84, 0.1), "hand_r": Vector3(0.36, 1.84, 0.1), "spine": Vector3(15, 4, 0)}],
		[1.7, {"spine": Vector3(13, -4, 0)}], [2.6, up]]


static func _rubbing_neck() -> Array:
	var up := {"arm_l": 1.0, "curl_l": 0.4, "hand_l": Vector3(-0.12, 1.52, 0.08), "elbow_l": Vector3(-1, 0.2, -0.5),
		"fingers_l": Vector3(0.9, 0.1, 0.4), "palm_l": Vector3(0.3, 0, -1), "head": Vector3(-14, 0, 6), "spine": Vector3(-3, 0, 0)}
	return [[0.0, up], [0.7, {"head": Vector3(-8, 14, 12), "hand_l": Vector3(-0.1, 1.49, 0.09)}],
		[1.4, {"head": Vector3(-8, -14, -6), "hand_l": Vector3(-0.12, 1.53, 0.08)}], [2.4, up]]


## Twee stappen op de plaats, romp de kant van de klap op, armen wijd.
static func _staggering(way: Vector3) -> Array:
	var start := OfficeClips.STANDING
	var tilt := Vector3(way.z, 0, -way.x)
	var first := "foot_l" if way.x <= 0.0 else "foot_r"
	var second := "foot_r" if first == "foot_l" else "foot_l"
	var out := way * 0.24
	return [
		[0.0, start],
		[0.12, {"lean": tilt * 13.0, "spine": tilt * 10.0, "head": tilt * -14.0, "hips": start["hips"] + way * 0.05 + Vector3.DOWN * 0.03,
			first: start[first] + out * 0.5 + Vector3.UP * 0.12,
			"hand_l": Vector3(-0.55, 1.2, -0.1), "hand_r": Vector3(0.5, 1.32, -0.2),
			"fingers_l": Vector3(-1, 0.2, -0.3), "fingers_r": Vector3(1, 0.4, -0.3), "curl_l": 0.05, "curl_r": 0.05}],
		[0.25, {"hips": start["hips"] + way * 0.14 + Vector3.DOWN * 0.07, first: start[first] + out}],
		[0.4, {"lean": tilt * 7.0, "spine": tilt * -8.0, "head": tilt * 6.0, second: start[second] + out * 0.6 + Vector3.UP * 0.1,
			"hand_l": Vector3(-0.42, 1.3, -0.25), "hand_r": Vector3(0.55, 1.12, 0.0)}],
		[0.52, {"hips": start["hips"] + way * 0.16 + Vector3.DOWN * 0.05, second: start[second] + out * 0.8}],
		[0.85, start],
	]
