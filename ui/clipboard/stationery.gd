class_name Stationery
extends RefCounted
## Kleuren en potloodstreken voor alles van papier.

const PAPER := Color("e9e4d4")
const PAPER_SHADE := Color("cfc6af")
const INK := Color("2e2c29")
const PENCIL := Color("4b4a48")
const FAINT := Color("4b4a4870")
const BLUE := Color("2f5674")


## Rechte lijn uit de losse hand. Dezelfde plek geeft altijd dezelfde streek.
static func line(canvas: CanvasItem, from: Vector2, to: Vector2,
		color: Color = PENCIL, width: float = 1.4) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([from.round(), to.round()])
	var side := (to - from).normalized().orthogonal()
	var count := maxi(2, int(from.distance_to(to) / 18.0))
	var points: PackedVector2Array = []
	for i in count + 1:
		points.append(from.lerp(to, float(i) / count) + side * rng.randf_range(-0.6, 0.6))
	canvas.draw_polyline(points, color, width, true)


## Rechthoek waarvan de lijnen bij de hoeken net doorschieten.
static func box(canvas: CanvasItem, rect: Rect2, color: Color = PENCIL, width: float = 1.4) -> void:
	var a := rect.position
	var c := rect.end
	line(canvas, Vector2(a.x - 2, a.y), Vector2(c.x + 2, a.y), color, width)
	line(canvas, Vector2(c.x, a.y - 2), Vector2(c.x, c.y + 2), color, width)
	line(canvas, Vector2(c.x + 1, c.y), Vector2(a.x - 2, c.y), color, width)
	line(canvas, Vector2(a.x, c.y + 1), Vector2(a.x, a.y - 2), color, width)


## Schuine arcering binnen een rechthoek.
static func hatch(canvas: CanvasItem, rect: Rect2, color: Color, gap: float = 6.0) -> void:
	var offset := gap
	while offset < rect.size.x + rect.size.y:
		var from := Vector2(minf(offset, rect.size.x), maxf(0.0, offset - rect.size.x))
		var to := Vector2(maxf(0.0, offset - rect.size.y), minf(offset, rect.size.y))
		line(canvas, rect.position + from, rect.position + to, color, 1.0)
		offset += gap
