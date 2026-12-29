class_name RoundEnd
extends Node
## How the round ends: the player dies, or he leaves by the lift and gets
## the bill.

## Text for the end form when someone killed the player.
const BEATEN_BY: Dictionary[StringName, String] = {
	&"baton": "END_BEATEN",
	&"fist": "END_COLLEAGUE",
	&"thrown": "END_COLLEAGUE",
}

var state: RoundState
var pay: RoundPay
## The level the round is played in.
var level: Node


func _ready() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.health.died.connect(_on_player_died)


## What a cause is called on the end form.
static func method(cause: StringName) -> String:
	var key := "METHOD_" + String(cause).to_upper()
	return Texts.one(key if Texts.has(key) else "METHOD_UNKNOWN")


## Into the lift. From here on nobody can do anything to him.
func leave() -> void:
	if state.is_over:
		return
	state.is_over = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.is_untouchable = true
	player.finish()
	player.fight.drop_weapon()
	player.set_physics_process(false)
	var lines := pay.bill(state.alarms, state.elapsed)
	Career.complete(pay.earnings())
	lines.append(Texts.one("END_BALANCE", {"amount": Career.euros(Career.money)}))
	LiftExit.open_doors(level, 0.9)
	player.look.play(CharacterLook.Action.WALK)
	player.rotation.y = 0.0
	var walk := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var inside: Variant = LiftExit.inside(get_tree())
	var target: Vector3 = player.global_position if inside == null else inside
	target.y = player.global_position.y
	walk.tween_property(player, "global_position", target, 1.0).set_delay(0.3)
	walk.tween_callback(player.look.hide)
	walk.tween_interval(0.7)
	await walk.finished
	get_tree().call_group("office_hud", "show_end", "END_COMPLETE", "END_STAMP_CLOSED", lines,
			"END_NEXT" if Career.level > 1 else "END_AGAIN")


func _on_player_died() -> void:
	if state.is_over:
		return
	state.is_over = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var lines := Texts.all("END_SELF")
	if player.health.last_cause in BEATEN_BY:
		lines = [Texts.pick(BEATEN_BY[player.health.last_cause]), Texts.one("END_SELF_2")]
	get_tree().call_group("office_hud", "show_end", "END_INTERRUPTED", "END_STAMP_OPEN", lines)
