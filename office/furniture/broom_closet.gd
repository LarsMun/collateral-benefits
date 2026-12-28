class_name BroomCloset
extends Node3D
## Bezemkast waar precies één persoon in past. Wie erin zit, is voor iedereen
## weg en komt niet meer bij tot de ronde voorbij is of de speler hem eruit haalt.

const INSIDE := Vector3(0, 0.07, -0.02)
const OPEN_ANGLE := -1.9
const OPEN_TIME := 0.22
## Zo lang staat hij in de open kast voordat de deur dichtgaat.
const SHOW_TIME := 0.5
## Zo lang blijft iemand nog liggen nadat hij eruit is gehaald.
const OUT_SECONDS := 40.0
const THUMP_TIME := Vector2(14.0, 28.0)
const LINES: Array[String] = ["Bezet.", "Hier is geen bereik.", "Ik heb om twee uur een overleg.",
		"Is dit het nieuwe flexwerken?", "Er staat hier een bezem op mijn stoel.",
		"Wie gaat er over deze kast?", "Ik hoor hier niet. Ik ben van Finance."]

var occupant: Person

var _motion: Tween
var _thump_left: float = 0.0
var _last_line: int = -1
## De deur trilt alleen; hij kan gewoon open.
var _is_thumping: bool = false

@onready var _door: Node3D = $Door


func _ready() -> void:
	add_to_group("broom_closets")


func is_moving() -> bool:
	return _motion != null and _motion.is_running() and not _is_thumping


func put_in(person: Person) -> bool:
	if occupant != null or is_moving():
		return false
	occupant = person
	person.is_hidden = true
	person.knock_out(INF) # geen wekker; bij een dode doet dit niets
	person.collision_layer = 0
	person.global_transform = global_transform.orthonormalized() \
			* Transform3D(Basis(Vector3.UP, PI), INSIDE)
	person.reset_physics_interpolation()
	PeopleClips.play(person.look, PeopleClips.STOWED, 0.0)
	_thump_left = randf_range(THUMP_TIME.x, THUMP_TIME.y) * 0.5
	Sfx.play(self, &"door", global_position, -8.0)
	_restart()
	_motion.tween_property(_door, "rotation:y", OPEN_ANGLE, OPEN_TIME)
	_motion.tween_interval(SHOW_TIME)
	_motion.tween_property(_door, "rotation:y", 0.0, OPEN_TIME * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_motion.tween_callback(_on_closed)
	return true


## Legt hem languit voor de kast. Leeft hij nog, dan komt hij na een tijdje bij.
func take_out() -> Person:
	if occupant == null or is_moving():
		return null
	var person := occupant
	occupant = null
	person.is_hidden = false
	person.look.visible = true
	PeopleClips.finish(person.look)
	if person.is_unconscious():
		person.collision_layer = 8
		person.wake()
		person.knock_out(OUT_SECONDS)
		if PersonActions.of(person) != null:
			PersonActions.of(person).stop_turning()
	person.global_transform = global_transform.orthonormalized() \
			* Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.6, 0, 0.85))
	person.reset_physics_interpolation()
	Sfx.play(self, &"door", global_position, -8.0)
	_restart()
	_motion.tween_property(_door, "rotation:y", OPEN_ANGLE, OPEN_TIME)
	_motion.tween_interval(0.4)
	_motion.tween_property(_door, "rotation:y", 0.0, OPEN_TIME * 2.0)
	return person


func _physics_process(delta: float) -> void:
	if occupant == null or is_moving() or not is_instance_valid(occupant) or occupant.health.is_dead:
		return
	_thump_left -= delta
	if _thump_left <= 0.0:
		_thump_left = randf_range(THUMP_TIME.x, THUMP_TIME.y)
		_thump()


func _thump() -> void:
	_last_line = (_last_line + randi_range(1, LINES.size() - 1)) % LINES.size()
	Speech.say(self, LINES[_last_line])
	_restart()
	_is_thumping = true
	for i in 3:
		_motion.tween_callback(func() -> void: Sfx.play(self, &"slam", global_position, -16.0, 0.7))
		_motion.tween_property(_door, "rotation:y", -0.06, 0.05)
		_motion.tween_property(_door, "rotation:y", 0.0, 0.07)
		_motion.tween_interval(0.16)


func _on_closed() -> void:
	Sfx.play(self, &"slam", global_position, -10.0, 1.2)
	if is_instance_valid(occupant):
		occupant.look.visible = false


func _restart() -> void:
	_is_thumping = false
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
