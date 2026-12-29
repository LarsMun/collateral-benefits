class_name PlanSheet
extends VBoxContainer
## The "Plan of action" sheet: the steps of the AccidentPlan. Whatever the player has
## not yet carried out is blacked out.


## `number` and `total` if there are more plans; the clipboard does the paging.
func show_plan(plan: AccidentPlan, number: int = 1, total: int = 1) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(_text("CLIPBOARD_PLAN_TITLE", 18, Stationery.INK))
	if plan == null:
		add_child(_text("CLIPBOARD_NO_PLAN", 14, Stationery.INK))
		return
	if not plan.title.is_empty():
		add_child(_text(Texts.one("CLIPBOARD_PLAN_NAME", {"name": Texts.one(plan.title), "number": number, "total": total}), 15, Stationery.BLUE))
	add_child(_text(Texts.one("CLIPBOARD_PLAN_DONE",
			{"done": plan.done_count(), "total": plan.steps.size()}), 13, Stationery.PENCIL))
	add_child(_space(6))
	for i in plan.steps.size():
		add_child(PlanRow.new(i + 1, plan.steps[i]))
	add_child(_space(0))
	get_child(-1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_text("CLIPBOARD_PLAN_LEGEND", 13, Stationery.BLUE))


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
