class_name CoffeeFault
extends FaultReport
## Een storing melden aan de koffieautomaat. De klusjesman zet het klepje open en
## laat het zo. Is er geen klusjesman meer, of komt hij niet, dan doet de automaat
## het na een tijdje zelf.

const PLACE := Vector3(-0.1, 0.9, 0.35)
const NEAR := 1.8
const SELF_SERVICE_TIME := 6.0
const PATIENCE := 90.0

var coffee: CoffeeAccident

var _alone: float = 0.0
var _waited: float = 0.0
## Zolang hij bezig is, gaat er niemand voor de automaat staan.
var _keeper: Person


static func put_on(new_coffee: CoffeeAccident) -> CoffeeFault:
	var fault := CoffeeFault.new()
	fault.name = "CoffeeFault"
	fault.coffee = new_coffee
	fault.label = "ACTION_REPORT_FAULT"
	fault.work_time = 0.0
	fault.where = "FAULT_AT_COFFEE"
	fault.position = PLACE
	new_coffee.get_parent().add_child(fault)
	return fault


func can_perform() -> bool:
	return super() and not coffee.is_flap_open


func perform(actor: Node3D) -> bool:
	_alone = 0.0
	_waited = 0.0
	return super(actor)


func close() -> void:
	super()
	_free_spot()


func _physics_process(delta: float) -> void:
	if not is_in_group(GROUP):
		return
	var handyman := _handyman()
	if handyman == null:
		_free_spot()
	elif _is_at_work(handyman):
		coffee.open_flap()
		if coffee.spot != null and coffee.spot.claim(handyman):
			_keeper = handyman
		return
	if coffee.is_flap_open:
		return
	_waited += delta
	_alone = _alone + delta if handyman == null else 0.0
	if _alone >= SELF_SERVICE_TIME or _waited >= PATIENCE:
		close()
		coffee.open_flap()
		get_tree().call_group("office_hud", "announce", Texts.pick("COFFEE_SELF_SERVICE"))


## De klusjesman, als die nog kan komen.
func _handyman() -> Person:
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile != null and person.profile.job == StaffProfile.Job.HANDYMAN \
				and not person.is_helpless() and not person.is_hidden:
			return person
	return null


func _is_at_work(handyman: Person) -> bool:
	var routine := Routine.of(handyman) as HandymanRoutine
	return routine != null and routine.task == HandymanRoutine.Task.FAULT and routine.fault == self \
			and handyman.controller == routine and Reach.flat_distance(handyman.global_position, global_position) < NEAR


func _free_spot() -> void:
	if is_instance_valid(_keeper) and coffee.spot != null:
		coffee.spot.release(_keeper)
	_keeper = null
