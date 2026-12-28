class_name DeskCup
extends Sabotage
## Een kopje koffie op iemands bureau zetten. De eigenaar drinkt het op zodra hij
## daar zit te werken. Tot die tijd kan de speler het weer meenemen. Een collega
## koffie brengen mag iedereen zien.

enum Stage { EMPTY, WAITING, RISING, DRINKING }

const PLACE := Vector3(-0.33, 0.75, 0.3)
## Hij ruikt het pas na een tijdje.
const NOTICE_TIME := Vector2(1.5, 4.0)
## Boven het dagritme, onder samenloop en brandalarm.
const PRIORITY := 5

var coffee: CoffeeAccident
var panel: PatchPanel
var stage := Stage.EMPTY

var _drinker: Person
var _dose: CoffeeDose
var _left: float = 0.0
var _model: MeshInstance3D

@onready var _desk: Workstation = get_parent()


static func place_all(tree: SceneTree, new_coffee: CoffeeAccident, new_panel: PatchPanel) -> void:
	for desk: Workstation in tree.get_nodes_in_group("workstations"):
		var cup := DeskCup.new()
		cup.name = "DeskCup"
		cup.coffee = new_coffee
		cup.panel = new_panel
		desk.add_child(cup)


func _ready() -> void:
	super()
	label = "ACTION_CUP_PUT"
	work_time = 0.4
	position = PLACE
	_model = MeshInstance3D.new()
	_model.mesh = preload("res://office/furniture/meshes/coffee_cup.res")
	_model.scale = Vector3.ONE * 1.25
	_model.visible = false
	add_child(_model)
	var surface := CylinderMesh.new()
	surface.top_radius = 0.034
	surface.bottom_radius = 0.034
	surface.height = 0.006
	surface.material = (coffee.get_node("Gift/Surface") as MeshInstance3D).mesh.surface_get_material(0)
	var liquid := MeshInstance3D.new()
	liquid.mesh = surface
	liquid.position.y = 0.088
	_model.add_child(liquid)


func is_innocent() -> bool:
	return true


## Alleen met een kopje bij zich, of als er hier een staat. Anders zou elk bureau
## er een prompt bij krijgen.
func can_perform() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var is_carrying := player != null and Items.of(player).has(TakeCup.CUP)
	return is_carrying if stage == Stage.EMPTY else stage == Stage.WAITING and not is_carrying


## Komt de speler hier koffie brengen?
func is_delivery() -> bool:
	return stage == Stage.EMPTY and can_perform()


func blocked_reason(_actor: Node3D) -> String:
	if stage != Stage.EMPTY or _can_drink(panel.owner_of(_desk)):
		return ""
	return Texts.one("BLOCKED_NOBODY", {"number": panel.number_of(_desk)})


## Neerzetten, of weer meenemen. Zonder super(): dat zou getuigen opleveren.
func perform(actor: Node3D) -> bool:
	if not can_be_done_by(actor):
		return false
	if stage == Stage.EMPTY:
		Items.of(actor).remove(TakeCup.CUP)
		_wait()
	else:
		Items.of(actor).add(TakeCup.CUP)
		_clear()
	performed.emit()
	return true


func _physics_process(delta: float) -> void:
	match stage:
		Stage.WAITING:
			_drinker = panel.owner_of(_desk)
			if not _can_drink(_drinker) or not _is_working(_drinker):
				return
			_left -= delta
			if _left <= 0.0 and _drinker.take_control(self, PRIORITY):
				stage = Stage.RISING
				Speech.say(_drinker, Texts.pick("CUP_LINE"), 2.2)
				_drinker.act(CharacterLook.Action.DRINK)
		Stage.RISING:
			if not _is_held():
				_wait()
			elif not _drinker.is_changing_seat() and _drinker.look.action == CharacterLook.Action.DRINK:
				stage = Stage.DRINKING
				_model.visible = false
				_dose = coffee.serve_elsewhere(_drinker)
		Stage.DRINKING:
			_drink()


func _drink() -> void:
	if _dose.is_tasting():
		if _is_held():
			return
		_dose.cancel() # iets riep hem weg voor de slok
	var has_drunk := is_instance_valid(_drinker) and coffee.has_served(_drinker)
	if _is_held() and has_drunk and CoffeeClips.is_playing(_drinker.look, CoffeeClips.TASTE):
		return # nog even de laatste druppel
	if _is_held():
		_drinker.release_control(self)
	if has_drunk:
		_clear()
	else:
		_wait()


func _wait() -> void:
	stage = Stage.WAITING
	label = "ACTION_CUP_TAKE"
	_model.visible = true
	_left = randf_range(NOTICE_TIME.x, NOTICE_TIME.y)


func _clear() -> void:
	stage = Stage.EMPTY
	label = "ACTION_CUP_PUT"
	_model.visible = false


func _is_held() -> bool:
	return is_instance_valid(_drinker) and not _drinker.is_helpless() and _drinker.controller == self


func _can_drink(person: Person) -> bool:
	return person != null and not person.is_helpless() and not coffee.has_served(person)


## Zit hij hier gewoon te werken?
func _is_working(person: Person) -> bool:
	return person.controller is Routine and person.is_seated and not person.is_changing_seat() \
			and Reach.flat_distance(person.global_position, _desk.global_position) < 1.3
