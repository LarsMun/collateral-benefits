class_name MarkButton
extends Button
## Vakje op het papier met een getekend vinkje of kruisje.

var mark: Notebook.Mark
var is_marked: bool = false


func _init(new_mark: Notebook.Mark = Notebook.Mark.SUSPECT, marked: bool = false) -> void:
	mark = new_mark
	is_marked = marked
	custom_minimum_size = Vector2(30, 30)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	flat = true
	tooltip_text = "CLIPBOARD_MARK_SUSPECT" if mark == Notebook.Mark.SUSPECT else "CLIPBOARD_MARK_CLEARED"


func _draw() -> void:
	var box := Rect2(4, 4, 22, 22)
	if is_hovered():
		draw_rect(box, Color(1, 1, 1, 0.5))
	Stationery.box(self, box, Stationery.PENCIL if is_marked or is_hovered() else Stationery.FAINT, 1.3)
	var color := Stationery.INK if is_marked else Color(Stationery.PENCIL, 0.22)
	var width := 2.8 if is_marked else 1.6
	if mark == Notebook.Mark.SUSPECT:
		draw_polyline([Vector2(8, 15), Vector2(13, 21), Vector2(24, 5)], color, width, true)
	else:
		draw_line(Vector2(8, 8), Vector2(22, 22), color, width, true)
		draw_line(Vector2(22, 7), Vector2(8, 23), color, width, true)
