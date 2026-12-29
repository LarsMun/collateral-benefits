class_name Speech
extends Label3D
## Short text above someone's head. Disappears by itself; a new one replaces the old.

const HEIGHT := 2.7


static func say(speaker: Node3D, line: String, seconds: float = 2.4) -> void:
	# The HUD draws it as a bubble when there is one; otherwise it hangs above him.
	if speaker.get_tree().has_group("office_hud"):
		speaker.get_tree().call_group("office_hud", "say", speaker, line, seconds)
		return
	for child in speaker.get_children():
		if child is Speech:
			child.queue_free()
	var speech := Speech.new()
	speech.text = line
	speaker.add_child(speech)
	speech.get_tree().create_timer(seconds, false, true).timeout.connect(speech.queue_free)


func _init() -> void:
	position.y = HEIGHT
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 12
	outline_render_priority = 11
	modulate = Color(0.96, 0.92, 0.82)
	outline_modulate = Color(0.07, 0.075, 0.085)
	font_size = 52
	outline_size = 18
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
