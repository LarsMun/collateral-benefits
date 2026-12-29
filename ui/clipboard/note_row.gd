class_name NoteRow
extends HBoxContainer
## One line on the notes sheet: sketch, description and verdict.

signal mark_pressed(entry: Notebook.Entry, mark: Notebook.Mark)

var entry: Notebook.Entry


func _init(new_entry: Notebook.Entry) -> void:
	entry = new_entry
	add_theme_constant_override("separation", 8)
	var portrait := Portrait.new()
	portrait.appearance = entry.appearance
	add_child(portrait)

	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lines.add_theme_constant_override("separation", -2)
	add_child(lines)
	var texts := describe(entry.appearance)
	lines.add_child(_label(texts[0], 14, Stationery.INK))
	lines.add_child(_label(texts[1], 13, Stationery.PENCIL))
	lines.add_child(_label(_status(), 12, Stationery.BLUE))

	for mark: Notebook.Mark in [Notebook.Mark.SUSPECT, Notebook.Mark.CLEARED]:
		var button := MarkButton.new(mark, entry.mark == mark)
		button.pressed.connect(func() -> void: mark_pressed.emit(entry, mark))
		add_child(button)
	if entry.mark == Notebook.Mark.CLEARED:
		portrait.is_faded = true
		lines.modulate.a = 0.5


## Two short lines: head, and then clothing with what stands out.
static func describe(appearance: Appearance) -> PackedStringArray:
	var parts := appearance.describe()
	var head: PackedStringArray = [parts["hair"]]
	if parts.has("face"):
		head.append(parts["face"])
	if appearance.has_glasses:
		head.append(Texts.one("LOOK_GLASSES"))
	var body: PackedStringArray = [parts["clothes"]]
	if parts.has("tie") and not appearance.has_guard_gear:
		body.append(parts["tie"])
	elif parts.has("trousers") and not appearance.has_guard_gear:
		body.append(parts["trousers"])
	if appearance.has_headset:
		body.append(Texts.one("LOOK_HEADSET"))
	return [_capitalized("%s, %s" % [parts["person"], ", ".join(head)]), ", ".join(body)]


func _status() -> String:
	var place := "CLIPBOARD_SEEN_CORRIDOR" if entry.last_room.is_empty() else entry.last_room
	return Texts.one("CLIPBOARD_SEEN_SPOKEN" if entry.was_spoken else "CLIPBOARD_SEEN", {"place": Texts.one(place)})


static func _capitalized(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
