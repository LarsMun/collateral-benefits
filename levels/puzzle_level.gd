class_name PuzzleLevel
extends Node3D
## Regelt een puzzelkamer: munitie, HUD, winnen, verliezen en opnieuw beginnen.
## Gewonnen als alle bewakers in het level dood zijn.

@export var bullets: int = 3
@export var weapon: WeaponData
## Pauze tussen de laatste dode en de melding, zodat je het kunt zien gebeuren.
@export var report_delay: float = 2.2

var _guards_left: int = 0
var _time: float = 0.0
var _finished: bool = false

@onready var player: Player = $Player
@onready var report: IncidentReport = $HUD/Report
@onready var bullets_label: Label = $HUD/Bullets


func _ready() -> void:
	player.gun.weapon = weapon
	player.gun.ammo = bullets
	player.gun.fired.connect(_update_bullets)
	player.health.died.connect(_on_player_died)
	for guard: Guard in get_tree().get_nodes_in_group("guards"):
		_guards_left += 1
		guard.health.died.connect(_on_guard_died.bind(guard.health))
	_update_bullets()


func _process(delta: float) -> void:
	if not _finished:
		_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _update_bullets() -> void:
	bullets_label.text = "Kogels: %d" % player.gun.ammo


func _on_guard_died(health: Health) -> void:
	_guards_left -= 1
	if _guards_left > 0 or _finished:
		return
	_finished = true
	var cause := health.last_cause
	var used := bullets - player.gun.ammo
	await get_tree().create_timer(report_delay).timeout
	if not player.health.is_dead:
		report.show_success(cause, used, _time)


func _on_player_died() -> void:
	_finished = true
	player.set_physics_process(false)
	player.hide()
	player.collision_layer = 0
	var crushed := player.health.last_cause == Press.CAUSE
	Gore.pool(self, player.global_position, 1.2 if crushed else 0.8)
	if not crushed:
		Gore.chunks(self, player.global_position + Vector3.UP, 8)
	await get_tree().create_timer(0.8).timeout
	report.show_failure(player.health.last_cause)
