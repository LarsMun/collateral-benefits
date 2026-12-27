class_name CakeClips
extends RefCounted
## Bewegingen voor de traktatie, in dezelfde notatie als OfficeClips: klappen,
## eten, boeren, lachen en vijf manieren om te vallen.

const LIBRARY := &"cake"
const CLAP := &"clap"
const EAT := &"eat"
const BURP := &"burp"
const LAUGH := &"laugh"
## Handen op de buik, wachten op zijn beurt.
const QUEASY := &"queasy"
const PLANK := &"plank"
const BALLOON := &"balloon"
const PIROUETTE := &"pirouette"
const BOW := &"bow"
const FACEPLANT := &"faceplant"

## Tijdstippen waarop beeld en geluid moeten aansluiten.
const EAT_TIME := 5.8
const BITE := 1.2
const BURP_AT := 0.9
const LAUGH_TIME := 2.6
const PLANK_HIT := 0.95
const BALLOON_POP := 0.95
const BALLOON_FLAT := 2.0
const SPIN_TIME := 1.25
const SPIN_HIT := 1.85
const BOW_HIT := 1.35
const SPLAT := 1.75

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


## Rekent de bewegingen alvast uit, zodat het beeld niet hapert.
static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		var clips := {
			CLAP: [_clap(), 2.0, true], EAT: [_eat(), EAT_TIME, true],
			BURP: [_burp(), LAUGH_TIME, false], LAUGH: [_laugh(), LAUGH_TIME, false],
			QUEASY: [_queasy(), 1.6, true], PLANK: [_plank(), 1.4, false],
			BALLOON: [_balloon(), 2.3, false], PIROUETTE: [_pirouette(), 2.6, false],
			BOW: [_bow(), 1.9, false], FACEPLANT: [_faceplant(), 2.9, false],
		}
		for id: StringName in clips:
			result.add_animation(id, OfficeClips._bake(rig, model,
					{"keys": clips[id][0], "length": clips[id][1], "loops": clips[id][2]}))
		_libraries[model] = result
	return _libraries[model]


## Speelt een beweging over de gewone animatie heen.
static func play(look: CharacterLook, clip: StringName, blend: float = 0.2, speed: float = 1.0,
		from: float = 0.0) -> void:
	if look.appearance == null:
		return
	var player := _player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.speed_scale = speed
	if player.current_animation == _path(clip):
		player.stop(true)
	player.play(_path(clip), blend)
	player.seek(from)


static func is_playing(look: CharacterLook, clip: StringName) -> bool:
	return look.appearance != null and _player_of(look).current_animation == _path(clip)


## Terug naar wat hij aan het doen was, tenzij iets anders het al overnam.
static func finish(look: CharacterLook, clips: Array[StringName]) -> void:
	for clip in clips:
		if is_playing(look, clip):
			_player_of(look).speed_scale = 1.0
			_player_of(look).play(CharacterLook.CLIPS[look.action], 0.25)
			return


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


# --- Vrolijk ---

static func _clap() -> Array:
	var open := {
		"elbow_l": Vector3(-1, -0.5, 0.3), "elbow_r": Vector3(1, -0.5, 0.3),
		"fingers_l": Vector3(0.25, 0.9, -1), "fingers_r": Vector3(-0.25, 0.9, -1),
		"palm_l": Vector3(1, 0, 0), "palm_r": Vector3(-1, 0, 0), "curl_l": 0.05, "curl_r": 0.05,
		"hand_l": Vector3(-0.24, 1.30, -0.30), "hand_r": Vector3(0.24, 1.30, -0.30),
		"hips": Vector3(0, 0.885, 0.03),
	}
	var shut := {"hand_l": Vector3(-0.035, 1.28, -0.34), "hand_r": Vector3(0.035, 1.28, -0.34),
		"hips": Vector3(0, 0.85, 0.03)}
	var keys: Array = [[0.0, OfficeClips.STANDING.merged(open, true)]]
	for i in 4:
		var side := 1.0 if i < 2 else -1.0
		keys.append([i * 0.5 + 0.2, shut.merged({"spine": Vector3(-2, 0, 5.0 * side), "head": Vector3(6, 0, 9.0 * side)})])
		keys.append([i * 0.5 + 0.5, open])
	return keys


static func _holding_plate() -> Dictionary:
	return OfficeClips.STANDING.merged({
		"hand_l": Vector3(-0.13, 1.14, -0.32), "elbow_l": Vector3(-0.6, -1, 0.4),
		"fingers_l": Vector3(0.3, 0, -1), "palm_l": Vector3(0, 1, 0), "curl_l": 0.1,
		"hand_r": Vector3(0.10, 1.22, -0.34), "elbow_r": Vector3(0.8, -0.8, 0.3),
		"fingers_r": Vector3(-0.6, -0.2, -0.7), "palm_r": Vector3(-0.5, -1, 0), "curl_r": 0.6,
		"head": Vector3(-14, 4, 0),
	}, true)


static func _eat() -> Array:
	var start := _holding_plate()
	return [
		[0.0, start],
		[0.45, {"hand_r": Vector3(0.0, 1.19, -0.36)}],
		[0.65, {"hand_r": Vector3(0.02, 1.17, -0.35)}],
		[BITE, {"hand_r": Vector3(0.07, 1.47, -0.23), "elbow_r": Vector3(1, -0.2, 0), "fingers_r": Vector3(-0.8, 0.3, 0.1),
			"head": Vector3(8, 0, 0), "spine": Vector3(-4, 0, 0)}],
		[BITE + 0.25, {}],
		[1.9, start],
		# Kauwen en goedkeurend knikken.
		[2.2, {"head": Vector3(2, -8, 0)}], [2.45, {"head": Vector3(-10, -8, 0)}], [2.7, {"head": Vector3(2, -8, 0)}],
		[2.95, {"head": Vector3(-10, -8, 0)}], [3.2, {"head": Vector3(2, -4, 0)}],
		[4.2, {"head": Vector3(0, 12, 0)}],
		[EAT_TIME, start],
	]


## Borst vooruit, boer, hand voor de mond, om zich heen kijken.
static func _burp() -> Array:
	return [
		[0.0, _holding_plate()],
		[0.3, {"spine": Vector3(-16, 0, 0), "head": Vector3(-14, 0, 0), "hand_r": Vector3(0.06, 1.0, -0.2)}],
		[0.7, {"spine": Vector3(20, 0, 0), "head": Vector3(-4, 0, 0), "hips": Vector3(0, 0.9, 0.0)}],
		[BURP_AT, {"spine": Vector3(-6, 0, 0), "head": Vector3(30, 0, 0), "hips": Vector3(0, 0.86, 0.03)}],
		[1.3, {"head": Vector3(26, 0, 0)}],
		[1.55, {"spine": Vector3(-4, 0, 0), "head": Vector3(0, -30, 0),
			"hand_r": Vector3(0.05, 1.46, -0.24), "elbow_r": Vector3(1, -0.6, 0), "fingers_r": Vector3(-1, 0.3, 0),
			"palm_r": Vector3(0, 0, 1), "curl_r": 0.1}],
		[2.1, {"head": Vector3(0, 30, 0)}],
		[LAUGH_TIME, _holding_plate()],
	]


static func _laugh() -> Array:
	var start := _holding_plate()
	var keys: Array = [[0.0, start], [0.95, {}]]
	var hold := {"hand_r": Vector3(0.07, 1.08, -0.2), "fingers_r": Vector3(-1, 0, -0.2), "palm_r": Vector3(0, 0, 1), "curl_r": 0.2}
	for i in 10:
		var up := i % 2 == 0
		keys.append([1.1 + i * 0.12, hold.merged({
			"spine": Vector3(16 if up else 8, 0, 0), "head": Vector3(20 if up else 10, 0, 6),
			"hips": Vector3(0, 0.89 if up else 0.85, 0.0)})])
	keys.append([LAUGH_TIME, start])
	return keys


# --- Vallen. Kijkrichting -Z; de speler ziet welke kant ze op gaan. ---

static func _queasy() -> Array:
	var start := OfficeClips.STANDING.merged({
		"hand_l": Vector3(-0.05, 1.03, -0.2), "hand_r": Vector3(0.05, 1.0, -0.21),
		"elbow_l": Vector3(-1, -0.2, 0.3), "elbow_r": Vector3(1, -0.2, 0.3),
		"fingers_l": Vector3(1, -0.2, -0.2), "fingers_r": Vector3(-1, -0.2, -0.2),
		"palm_l": Vector3(0, 0, 1), "palm_r": Vector3(0, 0, 1),
		"spine": Vector3(-12, 0, 6), "head": Vector3(8, 0, 12), "hips": Vector3(0.05, 0.83, 0.03),
	}, true)
	return [
		[0.0, start],
		[0.4, {"spine": Vector3(-18, 0, 0), "head": Vector3(-14, 0, 0), "hips": Vector3(0, 0.80, 0.03)}],
		[0.8, {"spine": Vector3(-12, 0, -6), "head": Vector3(8, 0, -12), "hips": Vector3(-0.05, 0.83, 0.03)}],
		[1.2, {"spine": Vector3(-6, 0, 0), "head": Vector3(18, 0, 0), "hips": Vector3(0, 0.85, 0.03)}],
		[1.6, start],
	]


## Stijf achterover om de hielen, als een plank.
static func _plank() -> Array:
	var stiff := {
		"hand_l": Vector3(-0.23, 0.98, -0.02), "hand_r": Vector3(0.23, 0.98, -0.02),
		"curl_l": 0.0, "curl_r": 0.0, "head": Vector3(6, 0, 0),
	}
	var keys: Array = [[0.0, OfficeClips.STANDING.merged(stiff, true)], [0.12, _tilted(-4.0)]]
	for i in 9:
		var part := i / 8.0
		keys.append([lerpf(0.35, PLANK_HIT, part), _tilted(lerpf(-2.0, 90.0, part * part))])
	keys.append([PLANK_HIT + 0.09, _tilted(83.0)])
	keys.append([PLANK_HIT + 0.2, _tilted(90.0)])
	keys.append([1.4, {"head": Vector3(-4, 14, 0)}])
	return keys


static func _tilted(degrees: float) -> Dictionary:
	var angle := deg_to_rad(degrees)
	var lift := 0.1 * sin(maxf(angle, 0.0))
	return {
		"hips": Vector3(0, 0.885 * cos(angle) + lift, 0.03 + 0.885 * sin(angle)), "lean": Vector3(degrees, 0, 0),
		"foot_l": Vector3(-0.1, 0.022 + lift, 0.02), "foot_r": Vector3(0.1, 0.022 + lift, 0.02),
		"knee_l": Vector3(-0.1, sin(angle), -cos(angle)), "knee_r": Vector3(0.1, sin(angle), -cos(angle)),
		"toe_l": Vector3(degrees, 8, 0), "toe_r": Vector3(degrees, -8, 0),
	}


## Opgeblazen met armen en benen wijd, daarna leeg en plat op zijn buik.
static func _balloon() -> Array:
	var star := {
		"hips": Vector3(0, 0.95, 0.03), "spine": Vector3(8, 0, 0), "head": Vector3(8, 0, 0),
		"foot_l": Vector3(-0.42, 0.24, 0.02), "foot_r": Vector3(0.42, 0.24, 0.02),
		"toe_l": Vector3(-30, 25, 0), "toe_r": Vector3(-30, -25, 0),
		"hand_l": Vector3(-0.62, 1.30, -0.04), "hand_r": Vector3(0.62, 1.30, -0.04),
		"elbow_l": Vector3(0, -0.3, 1), "elbow_r": Vector3(0, -0.3, 1),
		"fingers_l": Vector3(-1, 0.1, 0), "fingers_r": Vector3(1, 0.1, 0),
		"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0), "curl_l": 0.0, "curl_r": 0.0,
	}
	var flat := {
		"hips": Vector3(0, 0.13, 0.05), "lean": Vector3(-90, 0, 0), "spine": Vector3.ZERO, "head": Vector3(10, 30, 0),
		"foot_l": Vector3(-0.42, 0.12, 0.74), "foot_r": Vector3(0.40, 0.12, 0.76),
		"knee_l": Vector3(-0.4, -1, 0), "knee_r": Vector3(0.4, -1, 0),
		"toe_l": Vector3(-85, 25, 0), "toe_r": Vector3(-85, -25, 0),
		"hand_l": Vector3(-0.50, 1.72, -0.02), "hand_r": Vector3(0.56, 1.35, -0.02),
		"fingers_l": Vector3(-0.7, 1, 0), "fingers_r": Vector3(1, 0.2, 0),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1),
	}
	var limp := {"lean": Vector3(-50, 0, 0), "hips": Vector3(0, 0.6, 0.03), "head": Vector3(-20, 0, 0),
		"foot_l": Vector3(-0.2, 0.2, 0.62), "foot_r": Vector3(0.25, 0.1, 0.5),
		"hand_l": Vector3(-0.35, 1.0, -0.4), "hand_r": Vector3(0.35, 1.0, -0.4)}
	return [
		[0.0, OfficeClips.STANDING], [0.2, {"spine": Vector3(-8, 0, 0)}], [0.6, star], [BALLOON_POP, {}],
		[BALLOON_POP + 0.25, limp], [BALLOON_FLAT - 0.2, limp], [BALLOON_FLAT, flat], [2.3, {}],
	]


## Op één been, armen boven het hoofd. Het draaien zelf doet CakeDomino.
static func _pirouette() -> Array:
	var ballet := {
		"hips": Vector3(0, 0.90, 0.0), "head": Vector3(8, 0, 0),
		"foot_l": Vector3(-0.02, 0.05, 0.0), "toe_l": Vector3(-38, 0, 0),
		"foot_r": Vector3(0.10, 0.50, -0.02), "knee_r": Vector3(1, 0.1, -0.4), "toe_r": Vector3(-50, -40, 0),
		"hand_l": Vector3(-0.10, 1.86, -0.08), "hand_r": Vector3(0.10, 1.86, -0.08),
		"elbow_l": Vector3(-1, 0, -0.1), "elbow_r": Vector3(1, 0, -0.1),
		"fingers_l": Vector3(1, 0.6, 0), "fingers_r": Vector3(-1, 0.6, 0),
		"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0),
	}
	var flat: Dictionary = OfficeClips._slipping()[5][1]
	var dizzy := OfficeClips.STANDING.merged({"foot_l": Vector3(-0.26, 0.022, 0), "foot_r": Vector3(0.26, 0.022, 0.05),
		"hips": Vector3(0.05, 0.80, 0.03), "spine": Vector3(4, 0, 10), "head": Vector3(10, 0, 18),
		"hand_l": Vector3(-0.5, 1.2, -0.15), "hand_r": Vector3(0.5, 1.25, -0.1),
		"fingers_l": Vector3(-1, 0.2, 0), "fingers_r": Vector3(1, 0.2, 0)}, true)
	return [
		[0.0, OfficeClips.STANDING], [0.18, ballet], [SPIN_TIME, {}], [SPIN_TIME + 0.12, dizzy],
		[SPIN_TIME + 0.32, {"hips": Vector3(-0.06, 0.78, 0.05), "spine": Vector3(8, 0, -10), "head": Vector3(12, 0, -18)}],
		[SPIN_HIT, flat.merged({"foot_l": Vector3(-0.17, 0.80, -0.35), "foot_r": Vector3(0.19, 0.78, -0.35),
			"toe_l": Vector3(90, 8, 0), "toe_r": Vector3(90, -8, 0)}, true)],
		[SPIN_HIT + 0.35, {}],
		[SPIN_HIT + 0.6, {"foot_l": flat["foot_l"], "toe_l": flat["toe_l"]}],
		[2.6, {"foot_r": Vector3(0.34, 0.12, -0.72), "toe_r": flat["toe_r"]}],
	]


## Salueert, buigt en blijft met zijn hoofd op de vloer en zijn achterste omhoog staan.
static func _bow() -> Array:
	var salute := {
		"hand_r": Vector3(0.13, 1.62, -0.12), "elbow_r": Vector3(1, 0.1, -0.1),
		"fingers_r": Vector3(-0.8, 0.5, 0.1), "palm_r": Vector3(0, -0.5, -1), "curl_r": 0.0, "head": Vector3(8, 0, 0),
	}
	var down := {
		"hips": Vector3(0, 0.64, 0.16), "lean": Vector3(-132, 0, 0), "head": Vector3(-6, 0, 0),
		"foot_l": Vector3(-0.16, 0.05, 0.62), "foot_r": Vector3(0.16, 0.05, 0.62),
		"toe_l": Vector3(-35, 12, 0), "toe_r": Vector3(-35, -12, 0),
	}
	return [
		[0.0, OfficeClips.STANDING], [0.25, salute], [0.85, {}],
		[BOW_HIT, down],
		[BOW_HIT + 0.1, {"hips": Vector3(0, 0.70, 0.18)}],
		[BOW_HIT + 0.22, {"hips": Vector3(0, 0.64, 0.16)}],
		[1.9, {"hand_r": Vector3(0.36, 1.05, -0.03), "elbow_r": Vector3(0.4, 0, 1), "fingers_r": Vector3(0.3, -1, 0), "palm_r": Vector3(-1, 0, 0)}],
	]


## Kijkt links, kijkt rechts, haalt zijn schouders op. Dan de taart.
static func _faceplant() -> Array:
	var splat := {
		"hips": Vector3(0, 0.86, -0.10), "lean": Vector3(-80, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(6, 0, 0),
		"foot_l": Vector3(-0.12, 0.06, 0.10), "foot_r": Vector3(0.12, 0.06, 0.10),
		"toe_l": Vector3(-30, 8, 0), "toe_r": Vector3(-30, -8, 0),
		"hand_l": Vector3(-0.56, 1.42, -0.12), "hand_r": Vector3(0.56, 1.42, -0.12),
		"elbow_l": Vector3(0, 0.2, 1), "elbow_r": Vector3(0, 0.2, 1),
		"fingers_l": Vector3(-1, 0.2, 0), "fingers_r": Vector3(1, 0.2, 0),
		"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0,
	}
	return [
		[0.0, OfficeClips.STANDING],
		[0.25, {"head": Vector3(-4, 55, 0), "spine": Vector3(0, 14, 0)}], [0.55, {}],
		[0.8, {"head": Vector3(-4, -55, 0), "spine": Vector3(0, -14, 0)}], [1.05, {}],
		[1.2, {"head": Vector3(4, 0, 12), "spine": Vector3.ZERO,
			"hand_l": Vector3(-0.38, 1.24, -0.22), "hand_r": Vector3(0.38, 1.24, -0.22),
			"elbow_l": Vector3(-0.4, -1, 0.2), "elbow_r": Vector3(0.4, -1, 0.2),
			"fingers_l": Vector3(-0.7, 0.2, -1), "fingers_r": Vector3(0.7, 0.2, -1),
			"palm_l": Vector3(0, 1, 0), "palm_r": Vector3(0, 1, 0)}],
		[1.42, {}],
		[1.55, {"lean": Vector3(6, 0, 0), "head": Vector3(10, 0, 0)}],
		[SPLAT, splat],
		[SPLAT + 0.08, {"foot_l": Vector3(-0.12, 0.34, 0.42), "foot_r": Vector3(0.14, 0.42, 0.40), "toe_l": Vector3(-70, 8, 0), "toe_r": Vector3(-75, -8, 0)}],
		[SPLAT + 0.3, {"foot_l": splat["foot_l"], "toe_l": splat["toe_l"]}],
		[SPLAT + 0.6, {"foot_r": splat["foot_r"], "toe_r": splat["toe_r"]}],
		[2.9, {"hand_r": Vector3(0.52, 1.30, -0.16)}],
	]
