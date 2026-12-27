extends Node3D
## Ruwe versie van de kantoorverdieping. Een testpersoon loopt alle ruimtes af.

@onready var player: Player = $Player
@onready var tester: Person = $Tester

var _stops: Array[Spot] = []


func _ready() -> void:
	# Het pistool verdwijnt in taak 6 echt; tot die tijd is het leeg en onzichtbaar.
	player.gun.ammo = 0
	player.get_node("GunMesh").hide()
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		if not room.spots().is_empty():
			_stops.append(room.spots()[0])
	tester.arrived.connect(_next_stop)
	await get_tree().create_timer(1.0).timeout
	_next_stop()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _next_stop() -> void:
	var stop: Spot = _stops.pop_front()
	_stops.append(stop)
	tester.walk_to(stop.global_position)
