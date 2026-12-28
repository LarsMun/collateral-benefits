class_name PrintOrder
extends Sabotage
## Een printopdracht op naam van een ander, vanaf het apparaat zelf. Het nummer
## dat de speler noteerde (zie PatchPanel) bepaalt van wie. Die komt zijn afdruk
## ophalen, het papier loopt vast en hij reikt erin. Printen mag iedereen zien.

## Haast, maar net geen rennen.
const PACE := 2.2
## Zo lang mag het duren terwijl hij onderweg is, en in totaal (na een alarm
## komt hij alsnog). Daarna kan de speler opnieuw een opdracht sturen.
const GIVE_UP_TIME := 60.0
const MAX_TIME := 150.0
## Even kijken of het papier vanzelf loskomt.
const WAIT_TIME := 1.2
const FUMBLE_TIME := 1.6

## Null zolang er geen ronde loopt; dan valt er niets te sturen.
var panel: PatchPanel
## Wie zijn afdruk nu komt halen, of null.
var owner_on_way: Person
## Is er deze ronde al een opdracht verstuurd?
var has_sent: bool = false

var _visit := Gathering.new()
var _left: float = 0.0
var _total: float = 0.0
var _wait: float = 0.0
var _fumble: float = 0.0

@onready var _copier: CopierAccident = get_parent()


func _ready() -> void:
	super()
	_visit.name = "Visit"
	_visit.speed = PACE
	add_child(_visit)


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return panel != null and owner_on_way == null and _copier.phase not in [Accident.Phase.STRIKE, Accident.Phase.DONE]


func blocked_reason(_actor: Node3D) -> String:
	if panel.noted == null:
		return Texts.one("BLOCKED_NO_NUMBER")
	if _copier.phase == Accident.Phase.IDLE:
		return Texts.one("BLOCKED_GUARD_ON")
	var person := panel.owner_of(panel.noted)
	if person == null or person.is_helpless():
		return Texts.one("BLOCKED_NOBODY", {"number": panel.number_of(panel.noted)})
	return Texts.one("BLOCKED_COPIER_BUSY") if _copier.is_in_use() else ""


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	has_sent = true
	owner_on_way = panel.owner_of(panel.noted)
	_left = GIVE_UP_TIME
	_total = MAX_TIME
	_wait = WAIT_TIME
	_fumble = 0.0
	_copier.reserve(owner_on_way)
	_visit.call_person(owner_on_way, _copier.spot.global_position, _copier.global_position)
	_copier.machine.scan(0.6)
	Speech.say(owner_on_way, Texts.pick("PRINT_LINE"))
	performed.emit()
	get_tree().call_group("office_hud", "announce", Texts.one("PRINT_SENT", {"number": panel.number_of(panel.noted)}))
	return true


func _physics_process(delta: float) -> void:
	if owner_on_way == null:
		return
	if not is_instance_valid(owner_on_way) or owner_on_way.is_helpless() or _copier.phase == Accident.Phase.DONE:
		_finish()
		return
	_total -= delta
	if owner_on_way.controller == _visit:
		_left -= delta
	if _left <= 0.0 or _total <= 0.0:
		_finish()
		return
	_copier.reserve(owner_on_way) # zijn dagritme laat de plek los als hij opstaat
	if _visit.arrived_count() == 0:
		return
	_fumble -= delta
	if _fumble <= 0.0:
		_fumble = FUMBLE_TIME
		owner_on_way.look.play(CharacterLook.Action.INTERACT)
	_wait -= delta
	if _wait > 0.0:
		return
	match _copier.phase:
		Accident.Phase.IDLE:
			Speech.say(owner_on_way, Texts.pick("PRINT_FINE")) # intussen hersteld
			_finish()
		Accident.Phase.ARMED:
			_wait = WAIT_TIME
			_copier.jam_for(owner_on_way)


## Klaar of mislukt: iedereen en alles weer vrij.
func _finish() -> void:
	owner_on_way = null
	_copier.unreserve()
	_visit.dismiss()
