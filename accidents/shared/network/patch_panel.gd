class_name PatchPanel
extends Sabotage
## The patch panel in the server room. Pull the plug of the workstation you
## noted down, and whoever works there comes to look himself. Alone. Until he plugs himself
## back in at his desk, there is no power on his computer.

## The workstation got its power back, or lost it.
signal power_changed(desk: Workstation, is_on: bool)
## Its owner plugged himself back in.
signal plugged_in(desk: Workstation)

## A marker in this group says where the level hangs the patch panel.
const PLACES := &"patch_panel_places"
## Where the victim goes to stand, from the panel: with his back to the door.
const STAND := Vector3(0.0, -1.05, 0.86)
## This long he stands searching, plus whatever spread Gathering adds to it.
## At this pace a workstation is free for 30 to 45 seconds, and over 20 if he
## happened to be walking near the server room already. Speed-walking and stripping takes the
## player 9 to 15 seconds, walking 13 to 23. See test_computer_plan.
const SEARCH_TIME := 10.0
## In a hurry, but just not running.
const PACE := 2.2
## If he does not come, it is over by itself after this time.
const GIVE_UP_TIME := 70.0

## Workstation the player noted down, or null.
var noted: Workstation
## Who is on the way now, standing searching or going back, or null.
var victim: Person
## Workstation that is disconnected now, or null.
var offline: Workstation

var _visit := Gathering.new()
var _return := DeskReturn.new()
var _left: float = 0.0
var _give_up: float = 0.0


func _ready() -> void:
	super()
	label = "ACTION_UNPLUG"
	work_time = 1.4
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


## Hangs up the patch panel at the level's marker and puts a number on every
## desk. Null if the level marks no place for it.
static func place(level: Node) -> PatchPanel:
	var marker := level.get_tree().get_first_node_in_group(PLACES) as Node3D
	if marker == null:
		return null
	var panel := PatchPanel.new()
	panel.name = "PatchPanel"
	level.add_child(panel)
	panel.global_transform = marker.global_transform
	for desk: Workstation in level.get_tree().get_nodes_in_group("workstations"):
		var card := NetworkLabel.new()
		card.name = "NetworkLabel"
		card.panel = panel
		desk.add_child(card)
	return panel


## Where the victim stands searching.
func stand_point() -> Vector3:
	return to_global(STAND)


func number_of(desk: Workstation) -> String:
	return "%02d" % (get_tree().get_nodes_in_group("workstations").find(desk) + 1)


## Who belongs at this workstation, or null.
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
	_visit.call_person(victim, victim.nearest_walkable(stand_point()), global_position)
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


## Done searching: straight back, before his routine gets him.
func _on_dispersed() -> void:
	if is_instance_valid(victim) and not victim.health.is_dead:
		_return.start(victim, offline)
	else:
		_on_returned()


func _restore_power() -> void:
	_set_power(offline, true)
	plugged_in.emit(offline)


## Done, or he never comes any more. Then the workstation simply works again.
func _on_returned() -> void:
	_set_power(offline, true)
	offline = null
	victim = null


func _set_power(desk: Workstation, on: bool) -> void:
	power_changed.emit(desk, on)


## A plate with two rows of sockets and too many loose wires.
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
