class_name PlanSheet
extends VBoxContainer
## Het vel "Plan van aanpak": de stappen van het AccidentPlan. Wat de speler nog
## niet heeft uitgevoerd, is zwartgelakt.

const EMPTY_TEXT := "Nog geen plan. Improviseren is niet toegestaan."
const LEGEND := "Volgorde: vrij. Methode: onbesproken."


func show_plan(plan: AccidentPlan) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(_text("Plan van aanpak", 18, Stationery.INK))
	if plan == null:
		add_child(_text(EMPTY_TEXT, 14, Stationery.INK))
		return
	add_child(_text("Voltooid: %d van %d" % [plan.done_count(), plan.steps.size()], 13, Stationery.PENCIL))
	add_child(_space(6))
	for i in plan.steps.size():
		add_child(PlanRow.new(i + 1, plan.steps[i]))
	add_child(_space(0))
	get_child(-1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_text(LEGEND, 13, Stationery.BLUE))


func rows() -> Array[PlanRow]:
	var result: Array[PlanRow] = []
	for child in get_children():
		if child is PlanRow:
			result.append(child)
	return result


static func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _space(height: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size.y = height
	return space
