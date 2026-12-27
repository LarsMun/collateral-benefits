class_name Alarm
extends Node
## Het alarm van een level. Camera's zetten het aan met trigger(); bewakers
## houden het gaande met report() zolang ze de speler zien. Wie wil reageren,
## luistert naar de signals.

signal started
signal sighted(at: Vector3)
signal stopped

## Zo lang blijft het alarm aan nadat de speler voor het laatst gezien is.
@export var duration: float = 10.0
## Hoe rood het licht wordt op het hoogtepunt van de puls.
@export_range(0.0, 1.0, 0.05) var tint_strength: float = 0.5
@export var environment: WorldEnvironment
@export var sun: DirectionalLight3D

const ALARM_COLOR := Color(1.0, 0.1, 0.05)
const SIGHTING_INTERVAL := 0.5

var active: bool = false
var time_left: float = 0.0

var _since_sighting: float = 0.0
var _pulse: float = 0.0
var _ambient_color: Color
var _sun_color: Color
var _siren: AudioStreamPlayer


func _ready() -> void:
	# Kopie, anders blijft het rood hangen na een herstart van het level.
	environment.environment = environment.environment.duplicate()
	_ambient_color = environment.environment.ambient_light_color
	_sun_color = sun.light_color


func _physics_process(delta: float) -> void:
	if not active:
		return
	_since_sighting += delta
	time_left -= delta
	if time_left <= 0.0:
		active = false
		_tint(0.0)
		_siren.queue_free()
		stopped.emit()


func _process(delta: float) -> void:
	if active:
		_pulse += delta
		_tint(0.5 - 0.5 * cos(_pulse * TAU))


## Zet het alarm aan, of houd het gaande als het al loopt.
func trigger(at: Vector3) -> void:
	if not active:
		active = true
		_pulse = 0.0
		_since_sighting = SIGHTING_INTERVAL
		_siren = Sfx.loop(self, &"alarm", -16.0)
		started.emit()
	report(at)


## Meldt waar de speler is. Doet niets zolang er geen alarm is.
func report(at: Vector3) -> void:
	if not active:
		return
	time_left = duration
	if _since_sighting >= SIGHTING_INTERVAL:
		_since_sighting = 0.0
		sighted.emit(at)


func _tint(amount: float) -> void:
	environment.environment.ambient_light_color = _ambient_color.lerp(ALARM_COLOR, amount * tint_strength)
	sun.light_color = _sun_color.lerp(ALARM_COLOR, amount * tint_strength * 0.6)
