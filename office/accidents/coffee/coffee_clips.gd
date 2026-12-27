class_name CoffeeClips
extends RefCounted
## Bewegingen voor het koffieongeval, in dezelfde notatie als OfficeClips.

const LIBRARY := &"coffee"
## Ruiken, terugdeinzen, schouders ophalen, blazen, toch opdrinken.
const TASTE := &"taste"
## Lopen met het kopje voor zich uit.
const CARRY := &"carry"
## Rechtop, terwijl de buik de armen opzij duwt.
const BLOAT := &"bloat"
## Alles gestrekt, voor in de lucht.
const FLOAT := &"float"

## Tijdstippen in TASTE waarop beeld en geluid moeten aansluiten.
const SHRUG := 2.4
const BLOW := 3.0
const SIP := 4.0
const TASTE_TIME := 5.0
const BLOAT_TIME := 1.9

static var _libraries: Dictionary[StringName, AnimationLibrary] = {}


## Rekent de bewegingen alvast uit, zodat het beeld niet hapert.
static func library(model: StringName) -> AnimationLibrary:
	if not _libraries.has(model):
		var rig := PoseRig.new(CharacterParts.skeleton_of(model), CharacterParts.placement(model))
		var result := AnimationLibrary.new()
		result.add_animation(TASTE, OfficeClips._bake(rig, model,
				{"base": "Idle_Neutral", "length": TASTE_TIME, "keys": _taste()}))
		result.add_animation(CARRY, OfficeClips._bake(rig, model,
				{"base": "Walk", "loops": true, "length": 1.3333, "keys": [[0.0, _hold()]]}))
		result.add_animation(BLOAT, OfficeClips._bake(rig, model,
				{"room": true, "length": BLOAT_TIME, "keys": _bloat()}))
		result.add_animation(FLOAT, OfficeClips._bake(rig, model,
				{"room": true, "loops": true, "length": 0.4, "keys": _float()}))
		_libraries[model] = result
	return _libraries[model]


## Speelt een beweging over de gewone animatie heen.
static func play(look: CharacterLook, clip: StringName, blend: float) -> void:
	var player := player_of(look)
	if not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library(look.appearance.model))
	player.speed_scale = 1.0
	player.play(_path(clip), blend)


static func is_playing(look: CharacterLook, clip: StringName) -> bool:
	return player_of(look).current_animation == _path(clip)


## Terug naar wat hij aan het doen was, tenzij iets anders het al overnam.
static func finish(look: CharacterLook, clip: StringName) -> void:
	if is_playing(look, clip):
		player_of(look).play(CharacterLook.CLIPS[look.action], 0.25)


static func player_of(look: CharacterLook) -> AnimationPlayer:
	return look.get_node("Rig/AnimationPlayer")


static func _path(clip: StringName) -> String:
	return "%s/%s" % [LIBRARY, clip]


static func _hold() -> Dictionary:
	return OfficeClips._drinking()[0][1]


static func _taste() -> Array:
	var start := _hold()
	start.merge({
		"arm_l": 0.0, "curl_l": 0.2, "hand_l": Vector3(-0.27, 0.99, -0.06), "elbow_l": Vector3(-0.6, -1, 0.5),
		"fingers_l": Vector3(0, -1, -0.15), "palm_l": Vector3(1, 0, 0)})
	var nose := {
		"hand_r": Vector3(0.10, 1.40, -0.30), "elbow_r": Vector3(1, -0.7, 0.0),
		"fingers_r": Vector3(-0.8, 0.1, -0.6), "palm_r": Vector3(-0.6, 0, 0.8),
		"spine": Vector3(-10, 0, 0), "head": Vector3(-16, 0, 0),
	}
	var mouth := {
		"hand_r": Vector3(0.115, 1.455, -0.235), "elbow_r": Vector3(1, -0.7, -0.1),
		"fingers_r": Vector3(-0.8, 0.35, -0.55), "palm_r": Vector3(-0.55, 0.1, 0.85),
	}
	var keys: Array = [
		[0.0, start],
		[0.45, nose],
		# Snuf, snuf.
		[0.6, {"head": Vector3(-6, 0, 0)}],
		[0.75, {"head": Vector3(-17, 0, 0)}],
		[0.9, {"head": Vector3(-6, 0, 0)}],
		[1.1, {"head": Vector3(-17, 0, 0)}],
		# Oei. Kopje ver weg, hoofd de andere kant op.
		[1.3, {
			"hand_r": Vector3(0.30, 1.30, -0.50), "fingers_r": Vector3(-0.35, 0.05, -1), "palm_r": Vector3(-1, 0, 0.3),
			"spine": Vector3(16, 0, 0), "head": Vector3(12, 32, 8),
			"arm_l": 1.0, "hand_l": Vector3(-0.14, 1.42, -0.27), "elbow_l": Vector3(-1, -0.6, 0.1),
			"fingers_l": Vector3(0.5, 0.8, -0.2), "palm_l": Vector3(0.2, 0, 1)}],
		[1.85, {"head": Vector3(8, 28, 6)}],
		[2.15, {"spine": Vector3(4, 0, 0), "head": Vector3(-10, -10, 0)}],
		# Ach. Schouders op, hand omhoog.
		[SHRUG + 0.12, {
			"spine": Vector3(7, 0, 0), "head": Vector3(6, 0, 20),
			"hand_l": Vector3(-0.46, 1.36, -0.24), "elbow_l": Vector3(-0.5, -1, 0.3),
			"fingers_l": Vector3(-0.8, 0.3, -0.5), "palm_l": Vector3(0, 1, 0), "curl_l": 0.05,
			"hand_r": Vector3(0.36, 1.30, -0.36)}],
		[BLOW - 0.2, {}],
	]
	# Drie keer blazen.
	for i in 3:
		keys.append([BLOW + i * 0.27, nose.merged({"head": Vector3(-4, 0, 0), "spine": Vector3(2, 0, 0),
			"arm_l": 0.0}, true)])
		keys.append([BLOW + i * 0.27 + 0.14, nose.merged({"head": Vector3(-20, 0, 0), "spine": Vector3(-13, 0, 0),
			"arm_l": 0.0}, true)])
	keys.append_array([
		[SIP - 0.12, mouth.merged({"head": Vector3(2, 0, 0), "spine": Vector3.ZERO})],
		# In één teug.
		[SIP + 0.12, {"head": Vector3(26, 0, 0), "spine": Vector3(12, 0, 0),
			"fingers_r": Vector3(-0.8, 0.6, -0.2), "hand_r": Vector3(0.115, 1.50, -0.20)}],
		[SIP + 0.6, {}],
		[TASTE_TIME, start],
	])
	return keys


static func _bloat() -> Array:
	var keys: Array = [
		[0.0, OfficeClips.STANDING],
		# Handen op de buik: wat is dat?
		[0.25, {
			"head": Vector3(-26, 0, 0), "spine": Vector3(-6, 0, 0),
			"hand_l": Vector3(-0.20, 1.10, -0.30), "hand_r": Vector3(0.20, 1.10, -0.30),
			"elbow_l": Vector3(-1, -0.4, 0.4), "elbow_r": Vector3(1, -0.4, 0.4),
			"fingers_l": Vector3(0.5, 0.2, -0.6), "fingers_r": Vector3(-0.5, 0.2, -0.6),
			"palm_l": Vector3(0.4, 0, 1), "palm_r": Vector3(-0.4, 0, 1)}],
		[0.7, {"hand_l": Vector3(-0.30, 1.12, -0.42), "hand_r": Vector3(0.30, 1.12, -0.42)}],
	]
	# De buik wint: armen opzij, op de tenen, spartelen.
	for i in 9:
		var side := 1.0 if i % 2 == 0 else -1.0
		var up := i / 8.0
		keys.append([0.9 + i * 0.125, {
			"hips": Vector3(0.03 * side, 0.885 + 0.05 * up, 0.03), "lean": Vector3(5, 0, 3.0 * side),
			"spine": Vector3(8, 0, 0), "head": Vector3(8, 12.0 * side, 6.0 * side),
			"foot_l": Vector3(-0.2, 0.03 + 0.06 * up, 0.02), "foot_r": Vector3(0.2, 0.03 + 0.06 * up, 0.02),
			"toe_l": Vector3(-25.0 * up, 20, 0), "toe_r": Vector3(-25.0 * up, -20, 0),
			"hand_l": Vector3(-0.62, 1.28 + 0.14 * side, -0.12), "hand_r": Vector3(0.62, 1.28 - 0.14 * side, -0.12),
			"elbow_l": Vector3(0, -1, 0.3), "elbow_r": Vector3(0, -1, 0.3),
			"fingers_l": Vector3(-1, 0.3 * side, 0), "fingers_r": Vector3(1, -0.3 * side, 0),
			"palm_l": Vector3(0, -1, 0), "palm_r": Vector3(0, -1, 0), "curl_l": 0.0, "curl_r": 0.0}])
	return keys


static func _float() -> Array:
	var keys: Array = []
	for i in 5:
		var side := 1.0 if i % 2 == 0 else -1.0
		keys.append([i * 0.1, OfficeClips.STANDING.merged({
			"hips": Vector3(0, 0.95, 0.0), "lean": Vector3.ZERO, "spine": Vector3(10, 0, 0),
			"head": Vector3(14, 0, 9.0 * side),
			"foot_l": Vector3(-0.42, 0.20, -0.08 * side), "foot_r": Vector3(0.42, 0.20, 0.08 * side),
			"toe_l": Vector3(-35, 25, 0), "toe_r": Vector3(-35, -25, 0),
			"hand_l": Vector3(-0.62, 1.42 + 0.12 * side, -0.05), "hand_r": Vector3(0.62, 1.42 - 0.12 * side, -0.05),
			"elbow_l": Vector3(0, -1, 0.3), "elbow_r": Vector3(0, -1, 0.3),
			"fingers_l": Vector3(-1, 0.2, 0), "fingers_r": Vector3(1, 0.2, 0),
			"palm_l": Vector3(0, 0, -1), "palm_r": Vector3(0, 0, -1), "curl_l": 0.0, "curl_r": 0.0}, true)])
	return keys
