class_name PuzzleLevel
extends Node3D
## Regelt een puzzelkamer: munitie, HUD, winnen, verliezen en opnieuw beginnen.
## Gewonnen als er niet meer bewakers leven dan survivors_allowed.

## Volgorde van de kamers. In de editor spring je er met 1, 2, 3... naartoe.
const ROOMS: Array[String] = [
	"res://levels/room_1_timing.tscn",
	"res://levels/room_2_lure.tscn",
	"res://levels/room_3_conveyor.tscn",
	"res://levels/room_4_coffee.tscn",
	"res://levels/room_5_crane.tscn",
	"res://levels/room_6_hack.tscn",
]

@export var title: String = "Kamer"
## Korte uitleg onder de titel. Leeg laten mag.
@export_multiline var instruction: String = ""
## Kamer die na een geslaagde ronde komt. Leeg: dit is de laatste.
@export_file("*.tscn") var next_level: String = ""
## Zoveel bewakers mogen er overblijven.
@export var survivors_allowed: int = 0
## Extra zin onderaan de melding.
@export var closing_note: String = ""
@export var bullets: int = 3
@export var weapon: WeaponData
## Pauze tussen de laatste dode en de melding, zodat je het kunt zien gebeuren.
@export var report_delay: float = 2.2

var _guards_left: int = 0
var _time: float = 0.0
var _finished: bool = false
var _won: bool = false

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
	$HUD/Title.text = title
	$HUD/Instruction.text = instruction
	_update_bullets()
	Sfx.loop(self, &"ambience", -12.0)


func _process(delta: float) -> void:
	if not _finished:
		_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()
	elif event.is_action_pressed("interact") and _won and next_level:
		get_tree().change_scene_to_file.call_deferred(next_level)
	elif OS.is_debug_build() and event is InputEventKey and event.is_pressed():
		var number: int = event.keycode - KEY_1
		if number >= 0 and number < ROOMS.size():
			get_tree().change_scene_to_file.call_deferred(ROOMS[number])


func _update_bullets() -> void:
	bullets_label.visible = bullets > 0
	bullets_label.text = "Kogels: %d" % player.gun.ammo


func _on_guard_died(health: Health) -> void:
	_guards_left -= 1
	if _guards_left > survivors_allowed or _finished:
		return
	_finished = true
	var cause := health.last_cause
	var used := bullets - player.gun.ammo
	await get_tree().create_timer(report_delay).timeout
	if not player.health.is_dead:
		_won = true
		report.show_success(cause, used, _time, not next_level.is_empty(), closing_note)


func _on_player_died() -> void:
	_finished = true
	player.set_physics_process(false)
	player.hide()
	player.collision_layer = 0
	var crushed := player.health.last_cause == Press.CAUSE
	Gore.pool(self, player.global_position, 1.2 if crushed else 0.8)
	Sfx.play(self, &"squish", player.global_position)
	if not crushed:
		Gore.chunks(self, player.global_position + Vector3.UP, 8)
	await get_tree().create_timer(0.8).timeout
	report.show_failure(player.health.last_cause)
