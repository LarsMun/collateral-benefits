class_name PeopleClips
extends RefCounted
## Bewegingen voor alles wat de speler met mensen doet, in de notatie van
## OfficeClips. Ze gaan over de gewone animatie van CharacterLook heen.

const LIBRARY := &"people"
## Klap met het klembord. Raak op 0,4 s.
const BONK := &"bonk"
const SEARCH := &"search"
const REVIEW := &"review"
## Achterom iemand meetrekken, lopend en stil.
const HAUL := &"haul"
const HAUL_REST := &"haul_rest"
## Het slachtoffer: voeten omhoog, even schoppen, en staand in de kast.
const DRAGGED := &"dragged"
const KICK := &"kick"
const STOWED := &"stowed"
## Hiervoor zijn beide handen nodig.
const EMPTY_HANDS: Array[StringName] = [SEARCH, HAUL, HAUL_REST]

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		var clips := {
			BONK: {"base": "Idle_Neutral", "length": 0.8, "keys": _bonking()},
			SEARCH: {"base": "Idle_Neutral", "length": 0.8, "loops": true, "keys": _searching()},
			REVIEW: {"base": "Idle_Neutral", "length": 1.6, "keys": _reviewing()},
			HAUL: {"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, _hauling()]]},
			HAUL_REST: {"base": "Idle_Neutral", "loops": true, "length": 2.0, "keys": [[0.0, _hauling()]]},
			STOWED: {"room": true, "length": 0.4, "keys": _slumping()},
		}
		for id: StringName in clips:
			result.add_animation(id, OfficeClips._bake(rig, model, clips[id]))
		result.add_animation(DRAGGED, _lying(rig, model, [[0.0, 0.5, 0.0], [1.0, 0.5, 0.0]]))
		result.add_animation(KICK, _lying(rig, model,
				[[0.0, 0.0, 0.0], [0.12, 0.55, 0.1], [0.24, 0.3, 0.0], [0.34, 0.5, 0.1], [0.55, 0.0, 0.0]]))
		_libraries[model] = result
	return _libraries[model]


static func play(look: CharacterLook, clip: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	var player := _player_of(look)
	player.speed_scale = speed
	if player.assigned_animation == _path(clip):
		return
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.play(_path(clip), blend)
	for item in look._clipboard:
		item.visible = clip not in EMPTY_HANDS


## Terug naar wat hij aan het doen was, tenzij iets anders het al overnam.
static func finish(look: CharacterLook) -> void:
	var player := _player_of(look)
	if not player.assigned_animation.begins_with(LIBRARY + "/"):
		return
	look._start(look.action, 1.0, 0.25)
	if look.action == CharacterLook.Action.DEAD:
		player.seek(player.current_animation_length - 0.02) # hij ligt al


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


## Uithalen met twee handen boven het hoofd, en dan plat naar beneden.
static func _bonking() -> Array:
	var hold := OfficeClips.HOLD_BOARD.merged(OfficeClips.HOLD_PENCIL).merged({"spine": Vector3.ZERO, "head": Vector3.ZERO, "hop": Vector3.ZERO})
	return [
		[0.0, hold],
		[0.24, {"hand_l": Vector3(-0.1, 1.72, 0.02), "elbow_l": Vector3(-1, 0.1, -0.3), "fingers_l": Vector3(0.2, 1, 0.5), "palm_l": Vector3(0, 0.3, -1),
			"hand_r": Vector3(0.16, 1.7, 0.0), "elbow_r": Vector3(1, 0.1, -0.3), "fingers_r": Vector3(-0.2, 1, 0.4), "palm_r": Vector3(0, 0.3, -1),
			"curl_l": 0.6, "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hop": Vector3(0, 0.1, 0.02)}],
		[0.31, {}],
		[0.4, {"hand_l": Vector3(-0.08, 1.42, -0.52), "fingers_l": Vector3(0.1, -0.1, -1), "palm_l": Vector3(0, -1, 0),
			"hand_r": Vector3(0.2, 1.3, -0.42), "fingers_r": Vector3(-0.2, -0.2, -1), "palm_r": Vector3(-0.3, -1, 0),
			"spine": Vector3(-26, 0, 0), "head": Vector3(8, 0, 0), "hop": Vector3(0, 0, -0.08)}],
		[0.47, {"hand_l": Vector3(-0.08, 1.5, -0.5)}],
		[0.56, {"hand_l": Vector3(-0.08, 1.44, -0.52)}],
		[0.8, hold],
	]


## Door de knieën, romp voorover.
static func _crouching() -> Dictionary:
	return {
		"hips": Vector3(0, 0.42, 0.16), "lean": Vector3(-22, 0, 0), "spine": Vector3(-24, 0, 0), "head": Vector3(-6, 0, 0),
		"foot_l": Vector3(-0.16, 0.022, -0.1), "foot_r": Vector3(0.16, 0.05, 0.16),
		"knee_l": Vector3(-0.35, 0.3, -1), "knee_r": Vector3(0.35, 0.1, -1),
		"toe_l": Vector3(0, 10, 0), "toe_r": Vector3(-24, -10, 0),
	}


static func _searching() -> Array:
	var start := _crouching().merged({
		"hand_l": Vector3(-0.16, 1.02, -0.5), "hand_r": Vector3(0.14, 1.06, -0.46), "elbow_l": Vector3(-1, 0.2, 0.3), "elbow_r": Vector3(1, 0.2, 0.3),
		"fingers_l": Vector3(0.2, -0.6, -1), "fingers_r": Vector3(-0.2, -0.6, -1), "palm_l": Vector3(0, -1, 0.5), "palm_r": Vector3(0, -1, 0.5),
		"curl_l": 0.3, "curl_r": 0.3, "arm_l": 1.0, "arm_r": 1.0})
	return [
		[0.0, start],
		[0.2, {"hand_l": Vector3(-0.08, 1.1, -0.54), "hand_r": Vector3(0.24, 1.0, -0.42)}],
		[0.4, {"hand_l": Vector3(-0.24, 1.0, -0.46), "hand_r": Vector3(0.06, 1.12, -0.54), "head": Vector3(6, 25, 0)}],
		[0.6, {"hand_l": Vector3(-0.1, 1.12, -0.5), "hand_r": Vector3(0.22, 1.02, -0.5)}],
		[0.8, start],
	]


## Drie krabbels, het potlood hoog, en dan de punt achter de zin. Raak op 1,2 s.
static func _reviewing() -> Array:
	var writing := _crouching().merged(OfficeClips.HOLD_BOARD).merged(OfficeClips.HOLD_PENCIL).merged({"head": Vector3(-14, 6, 0)}, true)
	var keys: Array = [[0.0, writing]]
	for i in 5:
		keys.append([0.12 + i * 0.12, {"hand_r": Vector3(0.10 + 0.05 * (i % 2), 1.17 + 0.012 * (i % 2), -0.34)}])
	keys.append([0.78, {"head": Vector3(8, 0, 0)}])
	keys.append([1.0, {"hand_r": Vector3(0.22, 1.72, -0.12), "elbow_r": Vector3(1, 0.2, 0.2), "fingers_r": Vector3(-0.3, 0.9, -0.3), "spine": Vector3(-8, 0, 0)}])
	keys.append([1.1, {}])
	keys.append([1.2, {"hand_r": Vector3(0.12, 0.95, -0.52), "fingers_r": Vector3(-0.2, -1, -0.3), "palm_r": Vector3(-1, 0, 0), "spine": Vector3(-34, 0, 0), "head": Vector3(-8, 0, 0)}])
	keys.append([1.35, {}])
	keys.append([1.6, writing])
	return keys


static func _hauling() -> Dictionary:
	return {
		"hand_l": Vector3(-0.17, 0.92, 0.34), "hand_r": Vector3(0.17, 0.92, 0.34),
		"elbow_l": Vector3(-1, 0.2, 0.2), "elbow_r": Vector3(1, 0.2, 0.2),
		"fingers_l": Vector3(0.1, -0.8, 0.6), "fingers_r": Vector3(-0.1, -0.8, 0.6),
		"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0),
		"curl_l": 0.85, "curl_r": 0.85, "arm_l": 1.0, "arm_r": 1.0,
		"spine": Vector3(-22, 0, 0), "head": Vector3(16, 0, 0),
	}


## Rechtop tegen de bezems, hoofd op de borst.
static func _slumping() -> Array:
	var slack := OfficeClips.STANDING.merged({
		"hips": Vector3(0.03, 0.80, 0.08), "lean": Vector3(5, 0, 7), "spine": Vector3(-12, 0, -8), "head": Vector3(-42, 8, 14),
		"foot_l": Vector3(-0.1, 0.022, -0.1), "foot_r": Vector3(0.16, 0.022, -0.05),
		"knee_l": Vector3(0.3, 0, -1), "knee_r": Vector3(-0.3, 0, -1),
		"toe_l": Vector3(0, -14, 0), "toe_r": Vector3(0, 14, 0),
	}, true)
	return [[0.0, slack], [0.4, slack]]


## Op de rug zoals na het vallen. Elke sleutel: tijd, hoogte van de voeten, spreiding.
static func _lying(rig: PoseRig, model: StringName, keys: Array) -> Animation:
	var fall: Animation = OfficeClips.library(model).get_animation(&"dead")
	var result := rig.start_animation(CharacterParts.animation(model, "Idle"), keys[-1][0], false)
	for key: Array in keys:
		rig.sample(fall, fall.length)
		if key[1] > 0.0:
			for side: String in ["L", "R"]:
				var out := -1.0 if side == "L" else 1.0
				var foot := rig.pose_of(rig.bone("Foot." + side)).origin
				rig.place_foot(side, Vector3(out * (0.1 + key[2]), key[1], foot.z + 0.06),
						Vector3(out * 0.3, 1, -0.2), Vector3(75, 0, 0))
		rig.write_key(result, key[0])
	return result
