class_name FloorMap
extends Control
## Plattegrond met de plek en kijkrichting van de speler. Muren, deuropeningen en
## meubels komen uit de botsvormen van het level zelf, dus de kaart klopt altijd.
## Personeel staat er niet op: dat moet hij zelf vinden.

const MAX_PIXELS_PER_METER := 22.0
const FONT_SIZE := 14
## Kleiner dan dit liever niet: dan staat de naam rechtop.
const READABLE_SIZE := 12
const MIN_FONT_SIZE := 9

## Een brede verdieping staat een kwartslag gedraaid, zodat hij het vel vult.
var _is_turned: bool = false
## Hoekpunten in de wereld, vier per stuk.
var _walls: Array[PackedVector3Array] = []
var _furniture: Array[PackedVector3Array] = []
var _is_measured: bool = false
var _scale: float = 1.0
var _origin: Vector2


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## Elke ruimte met zijn vlak op het papier.
func room_rects() -> Dictionary[OfficeRoom, Rect2]:
	_fit()
	var result: Dictionary[OfficeRoom, Rect2] = {}
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		var half := Vector3(room.size.x, 0.0, room.size.y) / 2.0
		var corner := to_paper(room.to_global(-half))
		result[room] = Rect2(corner, to_paper(room.to_global(half)) - corner).abs()
	return result


func to_paper(point: Vector3) -> Vector2:
	return _origin + _flat(point) * _scale


func _flat(point: Vector3) -> Vector2:
	return Vector2(-point.z, point.x) if _is_turned else Vector2(point.x, point.z)


func _fit() -> void:
	var bounds := _bounds(false)
	_is_turned = bounds.size.x > bounds.size.y and size.y > size.x
	bounds = _bounds(_is_turned)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var room_left := size - Vector2(8, 8)
	_scale = minf(minf(room_left.x / bounds.size.x, room_left.y / bounds.size.y), MAX_PIXELS_PER_METER)
	_origin = size / 2.0 - bounds.get_center() * _scale


func _bounds(turned: bool) -> Rect2:
	_is_turned = turned
	var low := Vector2.INF
	var high := -Vector2.INF
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		var half := Vector3(room.size.x, 0.0, room.size.y) / 2.0
		for corner: Vector3 in [room.to_global(-half), room.to_global(half)]:
			low = low.min(_flat(corner))
			high = high.max(_flat(corner))
	return Rect2(low, high - low) if low.is_finite() else Rect2()


## Leest het level één keer in. Muren zijn hoog en horen bij het gebouw; wat lager
## is of op laag "props" staat, is een meubel.
func _measure() -> void:
	_is_measured = true
	var level := (get_tree().get_first_node_in_group("rooms") as Node).get_parent().get_parent()
	for shape: CollisionShape3D in level.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as StaticBody3D
		if body == null or shape.disabled or not shape.shape is BoxShape3D:
			continue
		var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
		var place := shape.global_transform
		var box := place * AABB(-half, half * 2.0)
		if box.end.y < 0.25 or box.position.y > 1.2:
			continue # vloer, of iets aan het plafond
		var corners: PackedVector3Array = [place * Vector3(-half.x, 0, -half.z), place * Vector3(half.x, 0, -half.z),
				place * Vector3(half.x, 0, half.z), place * Vector3(-half.x, 0, half.z)]
		if body.collision_layer & 1 and Reach._is_wall(body):
			_walls.append(corners)
		elif minf(box.size.x, box.size.z) > 0.2:
			_furniture.append(corners)


func _paper_shape(corners: PackedVector3Array) -> PackedVector2Array:
	var result: PackedVector2Array = []
	for corner in corners:
		result.append(to_paper(corner))
	return result


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var rects := room_rects()
	if rects.is_empty():
		_write(Rect2(Vector2.ZERO, size), Texts.one("CLIPBOARD_NO_MAP"), Stationery.PENCIL)
		return
	for room in rects:
		var rect := rects[room]
		var is_here := player != null and room.contains(player.global_position)
		draw_rect(rect, Color(1, 1, 1, 0.22))
		if is_here:
			Stationery.hatch(self, rect.grow(-2), Color(Stationery.BLUE, 0.28), 7.0)
	if not _is_measured:
		_measure()
	for corners in _furniture:
		var shape := _paper_shape(corners)
		draw_colored_polygon(shape, Color(Stationery.PENCIL, 0.14))
		shape.append(shape[0])
		draw_polyline(shape, Color(Stationery.PENCIL, 0.5), 1.0, true)
	for corners in _walls:
		draw_colored_polygon(_paper_shape(corners), Color(Stationery.INK, 0.82))
	for lift in Spot.of_kind(get_tree(), Spot.Kind.LIFT):
		_draw_lift(to_paper(lift.global_position + Vector3.BACK * 0.2))
	# Namen als laatste, zodat er geen lijn doorheen loopt. De pijl duwt ze opzij.
	for room in rects:
		var rect := rects[room]
		if player != null and room.contains(player.global_position):
			rect = _half_without(rect, to_paper(player.global_position))
		_write(rect, Texts.one(room.display_name), Stationery.INK)
	if player != null:
		_draw_player(player)


## De uitgang: een hokje met een pijl op en neer.
func _draw_lift(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Stationery.PAPER)
	draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Stationery.BLUE, false, 1.4)
	for way: float in [-1.0, 1.0]:
		draw_colored_polygon([at + Vector2(0, 6.5 * way), at + Vector2(-4, 1.5 * way), at + Vector2(4, 1.5 * way)], Stationery.BLUE)


## De helft van een ruimte waar de speler niet staat.
func _half_without(rect: Rect2, point: Vector2) -> Rect2:
	var half := Rect2(rect.position, rect.size * Vector2(1.0, 0.5))
	if point.y < rect.get_center().y:
		half.position.y += half.size.y
	return half


## Schrijft midden in een vlak; past het niet, dan kleiner of een kwartslag gedraaid.
func _write(rect: Rect2, text: String, color: Color) -> void:
	var font := get_theme_default_font()
	var middle := rect.get_center()
	var space := rect.size.x - 8.0
	var is_upright := rect.size.y > rect.size.x and _text_width(font, text, READABLE_SIZE) > space
	if is_upright:
		space = rect.size.y - 8.0
	var font_size := FONT_SIZE
	while font_size > MIN_FONT_SIZE and _text_width(font, text, font_size) > space:
		font_size -= 1
	var start := Vector2(-_text_width(font, text, font_size) / 2.0, font_size * 0.35)
	if is_upright:
		draw_set_transform(middle, -PI / 2.0)
	else:
		start = (start + middle).round()
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Stationery.PAPER)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	draw_set_transform(Vector2.ZERO)


func _text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _draw_player(player: Node3D) -> void:
	var at := to_paper(player.global_position)
	var ahead := (to_paper(player.global_position - player.global_basis.z) - at).normalized()
	var side := ahead.orthogonal()
	var arrow: PackedVector2Array = [
		at + ahead * 11.0, at - ahead * 7.0 + side * 7.0, at - ahead * 3.0, at - ahead * 7.0 - side * 7.0]
	draw_circle(at, 13.0, Color(Stationery.PAPER, 0.85), true, -1.0, true)
	draw_arc(at, 13.0, 0.0, TAU, 32, Stationery.BLUE, 1.2, true)
	draw_colored_polygon(arrow, Stationery.BLUE)
	arrow.append(arrow[0])
	draw_polyline(arrow, Stationery.BLUE, 1.0, true)
