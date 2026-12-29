class_name Frisk
extends PersonSabotage
## The pockets of someone who has been taken out.


func _init() -> void:
	label = "ACTION_FRISK"
	work_time = 0.8
	clip = PeopleClips.SEARCH
	icon = &"frisk"


func can_perform() -> bool:
	var items := person.get_node_or_null("Items") as Items
	return actions.is_down() and actions.has_settled() and items != null and not items.held.is_empty()


func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and actions.is_within_reach_of(actor)


func _do(actor: Node3D) -> bool:
	var pockets := Items.of(person)
	for item: StringName in pockets.held.duplicate():
		pockets.remove(item)
		Items.of(actor).add(item)
		var text := Texts.one("HUD_ITEM_TAKEN", {"item": Items.name_of(item)})
		get_tree().call_group("office_hud", "announce", text[0].to_upper() + text.substr(1))
	Sfx.play(person, &"pickup", global_position, -8.0)
	return true
