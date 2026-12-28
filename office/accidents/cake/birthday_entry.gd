class_name BirthdayEntry
extends Sabotage
## De verjaardagslijst op het bedieningspaneel van de bewaking. Wie de speler
## noteerde (zie PatchPanel), is vandaag jarig: het taartmoment komt eerder en hij
## krijgt de eerste hap. Een verkeerde naam is te overschrijven.

const CONSOLE := ^"Floor/Rooms/Bewaking/Furniture/Console"
const PLACE := Vector3(-0.3, 0.83, 0.22)

var panel: PatchPanel
var treat: TreatBreak
## Is er deze ronde al iemand jarig verklaard?
var has_entered: bool = false


## Null als dit level geen bewaking heeft.
static func put_in(level: Node, new_panel: PatchPanel, new_treat: TreatBreak) -> BirthdayEntry:
	var console := level.get_node_or_null(CONSOLE)
	if console == null or new_panel == null or new_treat == null:
		return null
	var entry := BirthdayEntry.new()
	entry.name = "BirthdayEntry"
	entry.panel = new_panel
	entry.treat = new_treat
	console.add_child(entry)
	return entry


func _ready() -> void:
	super()
	label = "ACTION_BIRTHDAY"
	work_time = 1.8
	position = PLACE
	_build()


## Zolang er taart is, kan er iemand jarig worden.
func can_perform() -> bool:
	return is_instance_valid(treat) and treat.stage != TreatBreak.Stage.CLOSED


func blocked_reason(_actor: Node3D) -> String:
	if panel.noted == null:
		return Texts.one("BLOCKED_NO_NUMBER")
	var person := panel.owner_of(panel.noted)
	if person == null or person.is_helpless():
		return Texts.one("BLOCKED_NOBODY", {"number": panel.number_of(panel.noted)})
	if not treat.can_celebrate():
		return Texts.one("BLOCKED_CAKE_BUSY")
	return Texts.one("BLOCKED_BIRTHDAY") if treat.honoured == person else ""


func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	var person := panel.owner_of(panel.noted)
	treat.celebrate(person)
	has_entered = true
	performed.emit()
	Events.sabotage_performed.emit(self, actor)
	get_tree().call_group("office_hud", "announce", Texts.pick("BIRTHDAY_SET", {"name": person.display_name}))
	return true


## Een plat schermpje dat schuin op het paneel staat.
func _build() -> void:
	var tilt := Node3D.new()
	tilt.rotation.x = deg_to_rad(-50.0)
	add_child(tilt)
	var builder := FurnitureBuilder.new()
	builder.box("plastic_beige", Vector3(0.34, 0.24, 0.025), Vector3.ZERO, 0.008)
	builder.box("server_dark", Vector3(0.3, 0.2, 0.004), Vector3(0, 0, 0.0145), 0.0)
	builder.box("plastic_dark", Vector3(0.12, 0.1, 0.03), Vector3(0, -0.06, -0.026), 0.004)
	var visual := MeshInstance3D.new()
	visual.mesh = builder.build()
	tilt.add_child(visual)
	var text := Label3D.new()
	text.text = "SIGN_BIRTHDAYS"
	text.font_size = 40
	text.pixel_size = 0.0007
	text.modulate = Color(0.72, 1.0, 0.92)
	text.outline_size = 0
	text.position.z = 0.02
	tilt.add_child(text)
