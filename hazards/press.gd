class_name Press
extends Node3D
## Pletpers. activate() laat hem één keer vallen; wie eronder staat, was eronder.

enum State { IDLE, FALLING, HOLDING, RISING }

const CAUSE := &"press"

@export var raised_height: float = 2.6
@export var pressed_height: float = 0.12
@export var fall_speed: float = 22.0
@export var rise_speed: float = 1.4
@export var hold_time: float = 0.9
## Hoogte waarop de plaat iemand raakt.
@export var kill_height: float = 1.7

var _state := State.IDLE
var _timer: float = 0.0

@onready var _plate: AnimatableBody3D = $Plate
@onready var _blood_rim: MeshInstance3D = $Plate/BloodRim
@onready var _kill_zone: Area3D = $KillZone


func _ready() -> void:
	_plate.position.y = raised_height


func activate() -> void:
	if _state == State.IDLE:
		_state = State.FALLING


func _physics_process(delta: float) -> void:
	match _state:
		State.FALLING:
			_move_plate(pressed_height, fall_speed * delta)
			if _plate.position.y <= kill_height:
				_crush()
			if _plate.position.y == pressed_height:
				get_tree().call_group("camera_rig", "shake", 0.35)
				Sfx.play(self, &"slam", global_position, 5.0)
				_timer = hold_time
				_state = State.HOLDING
		State.HOLDING:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.RISING
				Sfx.play(self, &"rise", global_position, -5.0)
		State.RISING:
			_move_plate(raised_height, rise_speed * delta)
			if _plate.position.y == raised_height:
				_state = State.IDLE


func _move_plate(goal: float, step: float) -> void:
	_plate.position.y = move_toward(_plate.position.y, goal, step)


func _crush() -> void:
	for body in _kill_zone.get_overlapping_bodies():
		var health := Health.of(body)
		if health == null or health.is_dead:
			continue
		health.take_damage(INF, CAUSE)
		_blood_rim.visible = true
		Sfx.play(self, &"squish", global_position, 4.0, 0.8)
		# De resten spuiten er aan de voorkant onderuit.
		for side: float in [-0.8, 0.0, 0.8]:
			Gore.chunks(get_tree().current_scene, to_global(Vector3(side, 0.4, 1.6)), 5)
