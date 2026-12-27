extends Control
## Het beeldmerk van de AI: open ring, oog en glimlach (zie office/look/ai_screen.gdshader).

const COLOR := Color("8cf2db")


func _draw() -> void:
	var middle := size / 2.0
	var radius := size.y * 0.42
	draw_arc(middle, radius, deg_to_rad(-26), deg_to_rad(290), 40, COLOR, 2.0, true)
	draw_arc(middle + Vector2(0, -radius * 0.1), radius * 0.56, deg_to_rad(38), deg_to_rad(142), 20, COLOR, 2.0, true)
	draw_circle(middle + Vector2(0, -radius * 0.25), radius * 0.16, COLOR, true, -1.0, true)
