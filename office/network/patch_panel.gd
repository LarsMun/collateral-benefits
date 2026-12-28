class_name PatchPanel
extends Sabotage
## Het schakelbord in de serverruimte. Trek de stekker uit van de werkplek die je
## genoteerd hebt, en wie daar werkt komt zelf kijken. Alleen. Tot hij zichzelf
## aan zijn bureau weer inplugt, staat er geen stroom op zijn computer.

const PLACE := Vector3(14.87, 1.05, -4.86)
## Waar het slachtoffer gaat staan, met zijn rug naar de deur.
const STAND := Vector3(14.87, 0.0, -4.0)
## Zo lang staat hij te zoeken, plus wat Gathering er aan spreiding bij doet.
## Met dit tempo is een werkplek 30 tot 45 seconden vrij, en ruim 20 als hij
## toevallig al bij de serverruimte liep. Snelwandelen en strippen kost de
## speler 9 tot 15 seconden, wandelen 13 tot 23. Zie test_computer_plan.
const SEARCH_TIME := 10.0
## Haast, maar net geen rennen.
const PACE := 2.2
## Komt hij niet, dan is het na deze tijd vanzelf voorbij.
const GIVE_UP_TIME := 70.0

## Werkplek die de speler genoteerd heeft, of null.
var noted: Workstation
## Wie er nu onderweg is, staat te zoeken of teruggaat, of null.
var victim: Person
## Werkplek die nu is losgekoppeld, of null.
var offline: Workstation

var _visit := Gathering.new()
var _return := DeskReturn.new()
var _left: float = 0.0
var _give_up: float = 0.0


func _ready() -> void:
	super()
	label = "ACTION_UNPLUG"
	work_time = 1.4
	position = PLACE
	_visit.name = "Visit"
	_visit.speed = PACE
	_visit.lines = Texts.all("NETWORK_LINE")
	add_child(_visit)
	_visit.dispersed.connect(_on_dispersed)
	_return.name = "Return"
	_return.speed = PACE
	_return.plugged_in.connect(_restore_power)
	_return.finished.connect(_on_returned)
	add_child(_return)
	_build()


## Hangt het schakelbord op en legt op elk bureau een nummer.
static func place(level: Node) -> PatchPanel:
	var panel := PatchPanel.new()
	panel.name = "PatchPanel"
	level.add_child(panel)
	for desk: Workstation in level.get_tree().get_nodes_in_group("workstations"):
		var card := NetworkLabel.new()
		card.name = "NetworkLabel"
		card.panel = panel
		desk.add_child(card)
	return panel


func number_of(desk: Workstation) -> String:
	return "%02d" % (get_tree().get_nodes_in_group("workstations").find(desk) + 1)


## Wie op deze werkplek hoort, of null.
func owner_of(desk: Workstation) -> Person:
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.global_position.distance_to(desk.global_position) > 1.2:
			continue
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.profile != null and person.profile.desk == spot.name:
				return person
	return null


func can_perform() -> bool:
	return offline == null


func blocked_reason(_actor: Node3D) -> String:
	if noted == null:
		return Texts.one("BLOCKED_NO_NUMBER")
	var person := owner_of(noted)
	if person == null or person.is_helpless():
		return Texts.one("BLOCKED_NOBODY", {"number": number_of(noted)})
	return ""


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	victim = owner_of(noted)
	_left = SEARCH_TIME
	_give_up = GIVE_UP_TIME
	offline = noted
	_set_power(offline, false)
	Sfx.play(self, &"hack", global_position, -8.0, 0.8)
	_visit.call_person(victim, victim.nearest_walkable(STAND), global_position)
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	get_tree().call_group("office_hud", "announce", Texts.one("NETWORK_DOWN", {"number": number_of(noted)}))
	return true


func _physics_process(delta: float) -> void:
	if not _visit.is_active():
		return
	_give_up -= delta
	if _visit.arrived_count() > 0:
		_left -= delta
	if _left <= 0.0 or _give_up <= 0.0:
		_visit.dismiss()


## Uitgezocht: rechtstreeks terug, voordat zijn dagritme hem krijgt.
func _on_dispersed() -> void:
	if is_instance_valid(victim) and not victim.health.is_dead:
		_return.start(victim, offline)
	else:
		_on_returned()


func _restore_power() -> void:
	_set_power(offline, true)
	var accident := _accident_of(offline)
	if accident != null:
		accident.greet()


## Klaar, of hij komt nooit meer. Dan doet de werkplek het gewoon weer.
func _on_returned() -> void:
	_set_power(offline, true)
	offline = null
	victim = null


func _set_power(desk: Workstation, on: bool) -> void:
	var accident := _accident_of(desk)
	if accident != null:
		accident.is_powered = on


func _accident_of(desk: Workstation) -> ComputerAccident:
	return desk.get_node_or_null("ComputerAccident") as ComputerAccident


## Een plaat met twee rijen aansluitingen en te veel losse draden.
func _build() -> void:
	var builder := FurnitureBuilder.new()
	builder.box("plastic_dark", Vector3(0.5, 0.26, 0.05), Vector3.ZERO, 0.006)
	for i in 10:
		var at := Vector3(-0.2 + (i % 5) * 0.1, 0.05 - (i / 5) * 0.1, 0.03)
		builder.box("chrome", Vector3(0.045, 0.035, 0.014), at, 0.003)
		var color: String = ["accent_mustard", "accent_teal", "accent_blue"][i % 3]
		builder.tube(color, FurnitureBuilder.smooth([at, at + Vector3(0.0, -0.02, 0.07),
				at + Vector3(0.04 - 0.02 * (i % 4), -0.2, 0.06), at + Vector3(0.08 - 0.04 * (i % 4), -0.42, 0.0)], 4), 0.007, 6)
	var visual := MeshInstance3D.new()
	visual.mesh = builder.build()
	add_child(visual)
