class_name Fitness
extends Node
## Inzetbaarheid: drie klappen, even onkwetsbaar na elke klap, en na een tijd
## rust komt er hooguit één klap terug. Op zijn laatste been laat hij een spoor na.

## De speler incasseerde iets. Voor het scherm.
signal hurt

const STROKES := 3
const STROKE := 34.0
const GRACE := 0.6
const REST_TIME := 12.0
const HEAL_PER_SECOND := 6.0

var _grace_left: float = 0.0
var _rest_left: float = 0.0
var _heal_to: float = 0.0
var _drip_left: float = 0.0

@onready var _player: Consultant = get_parent()


func _ready() -> void:
	Health.of(_player).damaged.connect(_on_damaged)


## Hoeveel gewone klappen hij nog kan hebben; 1,5 is een halve terug.
func strokes() -> float:
	var health := _player.health
	return clampf(STROKES - (health.max_health - health.current) / STROKE, 0.0, STROKES) if not health.is_dead else 0.0


func is_on_last() -> bool:
	return not _player.health.is_dead and strokes() <= 1.01


func is_shielded() -> bool:
	return _grace_left > 0.0


func start_grace() -> void:
	_grace_left = GRACE


func _on_damaged(_amount: float) -> void:
	var health := _player.health
	_rest_left = REST_TIME
	var lost := ceili((health.max_health - health.current) / STROKE - 0.01)
	_heal_to = health.max_health - STROKE * maxi(lost - 1, 0)
	hurt.emit()


func _physics_process(delta: float) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)
	var health := _player.health
	if health.is_dead:
		return
	_rest_left = maxf(_rest_left - delta, 0.0)
	if _rest_left == 0.0 and health.current < _heal_to:
		health.current = minf(health.current + HEAL_PER_SECOND * delta, _heal_to)
	if is_on_last():
		_drip(delta)


func _drip(delta: float) -> void:
	var is_moving := Vector2(_player.velocity.x, _player.velocity.z).length() > 0.3
	_drip_left -= delta * (1.0 if is_moving else 0.3)
	if _drip_left > 0.0 or not _player.is_on_floor():
		return
	_drip_left = randf_range(0.35, 0.9)
	var at := _player.global_position + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15))
	Gore.pool(_player.get_parent(), at, randf_range(0.03, 0.065), randi_range(0, 2), Gore.BLOOD, true)
