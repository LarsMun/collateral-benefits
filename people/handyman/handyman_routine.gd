class_name HandymanRoutine
extends Routine
## The handyman: a fixed round of jobs, followed by coffee. At every job
## he puts his toolbox down behind him. For coffee he leaves it at the last
## job. Broken or reported things go first, and never succeed.

## He discovers that the wrench is gone.
signal wrench_missed
## He has looked at something and leaves it as it is.
signal fault_dismissed(node: Node3D)

enum Task { NONE, JOB, FAULT, FETCH, BREAK }

const FAULT := &"fault"
const FETCH := &"fetch"
## In walking order, so that the round takes about 2.5 minutes. `node` goes from
## the room; `stand` is where he stands relative to it.
const JOBS: Array[Dictionary] = [
	{"id": &"lamp", "room": "OpenOffice", "node": ^"OpenOffice/Shell/Lights/FlickerFixture",
		"stand": Vector3(-1.3, 0, 0.3), "seconds": 15.0, "action": CharacterLook.Action.REPAIR_HIGH,
		"line": "HANDYMAN_LAMP"},
	{"id": &"grate", "room": "SmokingBalcony", "node": ^"Furniture/LooseGrate",
		"stand": Vector3(0, 0, 1.05), "seconds": 18.0, "action": CharacterLook.Action.REPAIR,
		"line": "HANDYMAN_GRATE"},
	{"id": &"server", "kind": Spot.Kind.SERVER, "seconds": 16.0, "action": CharacterLook.Action.REPAIR,
		"line": "HANDYMAN_SERVER"},
	{"id": &"fridge", "room": "Canteen", "node": ^"Furniture/Fridge",
		"stand": Vector3(0, 0, 1.3), "seconds": 14.0, "action": CharacterLook.Action.REPAIR,
		"line": "HANDYMAN_FRIDGE"},
	{"id": &"workshop", "kind": Spot.Kind.WORKSHOP, "seconds": 20.0, "action": CharacterLook.Action.REPAIR,
		"line": "HANDYMAN_WORKSHOP"},
	{"id": &"toilets", "room": "Toilets", "node": ^"Furniture/Washbasins",
		"stand": Vector3(0, 0, 1.0), "seconds": 14.0, "action": CharacterLook.Action.REPAIR,
		"line": "HANDYMAN_TOILETS"},
]
## In the workshop he sometimes takes a break, with his back to the workbench.
const REST_SPOT := &"WorkshopBreak"
const REST_CHANCE := 0.4

const FAULT_SECONDS := 12.0
const PICK_UP_SECONDS := 1.3
const SEARCH_SECONDS := 4.0
const WAKE_SECONDS := 3.0
const BOX_DISTANCE := 0.85
const CHECK_INTERVAL := 0.3
## Only whoever stands next to him hears him mutter.
const EARSHOT := 9.0

var toolbox: Toolbox
var task := Task.NONE
## Where he goes for a fault or what he is busy with.
var fault: Node3D

var _next_job: int = 0
var _break_due: bool = false
var _knows_missing: bool = false
var _woke: bool = false
var _search_left: float = 0.0
var _check_left: float = 0.0
var _tries: int = 0
## He has already looked at this.
var _dismissed: Dictionary[Node, bool] = {}


func _ready() -> void:
	super()
	toolbox = Toolbox.give_to(_person)
	_person.woke_up.connect(_on_woke_up)
	FaultReport.place_all(get_tree())


func _physics_process(delta: float) -> void:
	super(delta)
	if _person.controller != self:
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_INTERVAL
		if task in [Task.JOB, Task.BREAK] and _search_left <= 0.0 and _open_fault() != null:
			_mutter("HANDYMAN_CALLED")
			_drop_task() # he will redo the job itself later


## At work he does not talk, otherwise his round cannot be followed.
func can_chat() -> bool:
	return task == Task.BREAK and super()


## Starts on the first job at once.
func start_at_base(part: float = 1.0) -> void:
	var stop := _job_stop(JOBS[_next_job])
	if stop == null or not _person.take_control(self, 0):
		return
	_stop = stop
	_left = stop.seconds * part
	_person.global_position = stop.point
	_person.global_rotation.y = stop.angle
	_person.reset_physics_interpolation()
	task = Task.JOB
	_set_activity(stop.activity)
	_settle()


# --- Choosing ---

func _choose() -> void:
	task = Task.NONE
	if not _has_paths():
		_left = CHECK_INTERVAL
		return
	var called := _open_fault()
	if _break_due and called == null:
		_break_due = false
		if _start(Task.BREAK, _errand_stop(&"coffee")):
			return
	if not toolbox.is_carried() and _start(Task.FETCH, _fetch_stop()):
		return
	if called != null:
		fault = called
		if _start(Task.FAULT, _fault_stop(called)):
			return
		_dismiss(called)
	elif _start(Task.JOB, _job_stop(JOBS[_next_job])):
		return
	else:
		_advance()
	_left = 0.5 # failed: try the next one shortly


func _start(new_task: Task, stop: Stop) -> bool:
	if not _begin(stop):
		return false
	task = new_task
	return true


func _advance() -> void:
	_next_job = (_next_job + 1) % JOBS.size()
	if _next_job == 0:
		_break_due = true


## Something broken or a report, the nearest first.
func _open_fault() -> Node3D:
	var best: Node3D = null
	for group: StringName in [FaultReport.GROUP, &"broken"]:
		for node in get_tree().get_nodes_in_group(group):
			var thing := node as Node3D
			if thing == null or _dismissed.has(thing):
				continue
			if best == null or _distance(thing.global_position) < _distance(best.global_position):
				best = thing
	return best


func _job_stop(job: Dictionary) -> Stop:
	if job.has("kind"):
		var spots := Spot.of_kind(get_tree(), job["kind"])
		if job["kind"] == Spot.Kind.WORKSHOP:
			var wants_rest := randf() < REST_CHANCE
			spots = spots.filter(func(place: Spot) -> bool: return (place.name == REST_SPOT) == wants_rest)
		var spot := _free_spot(spots)
		return null if spot == null or _has_body(spot.global_position, 0.8) \
				else _spot_stop(job["id"], spot, job["seconds"],
						CharacterLook.Action.IDLE if spot.name == REST_SPOT else job["action"])
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		var node := room.get_node_or_null(job["node"]) as Node3D if room.name == job["room"] else null
		if node == null:
			continue
		var point: Vector3 = node.global_position + job["stand"]
		point.y = room.global_position.y
		if NavigationServer3D.map_get_iteration_id(_person.agent.get_navigation_map()) > 0:
			point = _person.nearest_walkable(point)
		return null if _has_body(point, 0.8) \
				else _work_stop(job["id"], point, node.global_position, job["seconds"], job["action"])
	return null


func _fault_stop(node: Node3D) -> Stop:
	var point := _place_near(node)
	return null if not point.is_finite() \
			else _work_stop(FAULT, point, node.global_position, FAULT_SECONDS, CharacterLook.Action.REPAIR)


func _fetch_stop() -> Stop:
	var box := toolbox.global_position
	var toward := _person.global_position - box
	toward.y = 0.0
	var point := _person.global_position
	if toward.length() > 1.0:
		point = _person.nearest_walkable(box + toward.normalized() * 0.5)
	var stop := _work_stop(FETCH, point, box, PICK_UP_SECONDS, CharacterLook.Action.INTERACT)
	if _stop != null and _stop.spot != null and _distance(_stop.point) < 1.0:
		stop.spot = _stop.spot # it is still standing there
	return stop


func _work_stop(id: StringName, point: Vector3, target: Vector3, seconds: float,
		action: CharacterLook.Action) -> Stop:
	var stop := Stop.new()
	stop.activity = id
	stop.point = point
	stop.angle = atan2(point.x - target.x, point.z - target.z)
	stop.seconds = seconds
	stop.action = action
	return stop


## Place to stand at a thing, preferably in front of it and in the same room.
func _place_near(node: Node3D) -> Vector3:
	var center := node.global_position
	center.y = _person.global_position.y
	var room := OfficeRoom.at(get_tree(), center)
	var front := node.global_basis.z
	var best := Vector3.INF
	var best_score := -INF
	for distance: float in [0.8, 1.05, 1.3, 1.6]:
		for i in 12:
			var offset := Vector3.BACK.rotated(Vector3.UP, i * TAU / 12.0)
			var point := center + offset * distance
			var score := offset.dot(front) - distance * 1.5
			if score > best_score and OfficeRoom.at(get_tree(), point) == room \
					and _flat(_person.nearest_walkable(point) - point) < 0.1 \
					and not _has_body(point, 0.8) and _can_reach(point):
				best = point
				best_score = score
	return best


# --- Being busy ---

func _settle() -> void:
	super()
	match task:
		Task.JOB, Task.FAULT:
			if toolbox.is_carried():
				_put_box_down()
				if _search_left <= 0.0:
					_mutter(_line_for_job() if task == Task.JOB else "HANDYMAN_LOOK")
		Task.FETCH:
			var offset := toolbox.global_position - _person.global_position
			if _flat(offset) > 0.1:
				_person.face(atan2(-offset.x, -offset.z))


## Behind him, with his back to it. Only beside him if that is not possible.
func _put_box_down() -> void:
	var turn := Basis(Vector3.UP, _stop.angle)
	var directions: Array[Vector3] = []
	for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0, PI / 2.0, -PI / 2.0]:
		directions.append(turn * Vector3.BACK.rotated(Vector3.UP, angle))
	toolbox.put_at(toolbox.free_place(_stop.point, directions, BOX_DISTANCE), _stop.angle)
	if not toolbox.has_wrench:
		_miss_wrench()


func _line_for_job() -> String:
	return "HANDYMAN_REST" if _is_resting() else JOBS[_next_job]["line"]


func _is_resting() -> bool:
	return _stop != null and _stop.spot != null and _stop.spot.name == REST_SPOT


## He suspects nobody; he is used to it.
func _miss_wrench() -> void:
	if _knows_missing:
		return
	_knows_missing = true
	_search_left = SEARCH_SECONDS
	_fidget_left = 0.0
	_person.act(CharacterLook.Action.IDLE)
	_mutter("HANDYMAN_MISSING", 3.5)
	wrench_missed.emit()


func _be_busy(delta: float) -> void:
	if _search_left <= 0.0:
		super(delta)
		return
	_left += delta * time_scale # searching comes out of his own time
	_search_left -= delta
	_fidget_left -= delta
	if _fidget_left <= 0.0:
		_fidget_left = 0.8
		_glancing = not _glancing
		_person.face(_person.rotation.y + (2.2 if _glancing else -1.7))
	if _search_left <= 0.0:
		_person.face(_stop.angle)
		_person.act(_stop.action)


func _finish() -> void:
	var done := task
	super()
	match done:
		Task.JOB:
			_advance()
		Task.FAULT:
			var is_report := is_instance_valid(fault) and fault is FaultReport
			_mutter("HANDYMAN_WORKING" if is_report else "HANDYMAN_BROKEN")
			_dismiss(fault)
		Task.FETCH:
			_take_box()
	task = Task.NONE


func _take_box() -> void:
	toolbox.pick_up(_person)
	# Whoever has just come round first checks whether he still has everything.
	if _woke and not toolbox.still_has_wrench() and not _knows_missing:
		_miss_wrench()
		_search_left = 0.0
		_left = 2.0
	_woke = false


func _dismiss(node: Node3D) -> void:
	fault = null
	_tries = 0
	if not is_instance_valid(node):
		return
	if node is FaultReport:
		(node as FaultReport).close()
	else:
		_dismissed[node] = true
	fault_dismissed.emit(node)


func _fail() -> void:
	super()
	_tries += 1
	if _tries >= 3:
		_tries = 0
		if task == Task.FAULT:
			_dismiss(fault)
		elif task == Task.JOB:
			_advance()
	task = Task.NONE


## Lets go of what he is busy with, without it being finished.
func _drop_task() -> void:
	_person.stop()
	_drop()


func _drop() -> void:
	super()
	task = Task.NONE
	_search_left = 0.0


func _on_woke_up() -> void:
	_woke = true
	_left = WAKE_SECONDS
	Speech.say(_person, Texts.one("HANDYMAN_WAKE"))


## Muttering is only audible if you stand next to him. `line` is a code.
func _mutter(line: String, seconds: float = 2.8) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and _distance(player.global_position) < EARSHOT \
			and OfficeRoom.at(get_tree(), player.global_position) == OfficeRoom.at(get_tree(), _person.global_position):
		Speech.say(_person, Texts.pick(line), seconds)
