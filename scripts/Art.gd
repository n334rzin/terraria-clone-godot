## Art.gd
## Static drawing helpers for soft, rounded procedural characters.
## All functions take a CanvasItem `ci` and draw in its local space.
class_name Art


## Filled ellipse (rounded body/head).
static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, seg: int = 22) -> void:
	var pts := PackedVector2Array()
	for i in range(seg):
		var a := TAU * float(i) / seg
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


## Capsule limb between two points (rounded ends).
static func limb(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var dir := b - a
	var r := w * 0.5
	if dir.length() < 0.01:
		ci.draw_circle(a, r, col)
		return
	var n := dir.orthogonal().normalized() * r
	ci.draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), col)
	ci.draw_circle(a, r, col)
	ci.draw_circle(b, r, col)


## Cute eye: white sclera, dark pupil looking toward `look`, plus a highlight.
static func eye(ci: CanvasItem, pos: Vector2, r: float, look: Vector2, pupil: Color = Color(0.08, 0.08, 0.14)) -> void:
	ci.draw_circle(pos, r, Color(0.98, 0.98, 1.0))
	var p := pos + look.normalized() * r * 0.35 if look.length() > 0.01 else pos
	ci.draw_circle(p, r * 0.6, pupil)
	ci.draw_circle(p - Vector2(r * 0.22, r * 0.28), r * 0.22, Color(1, 1, 1, 0.95))


## A glowing eye (HDR color so it blooms).
static func glow_eye(ci: CanvasItem, pos: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(pos, r * 1.6, Color(col.r, col.g, col.b, 0.25))
	ci.draw_circle(pos, r, col)
	ci.draw_circle(pos - Vector2(r * 0.2, r * 0.25), r * 0.35, Color(1, 1, 1, 0.9))


## Scalloped wing made of overlapping circles (bat/demon).
static func wing(ci: CanvasItem, base: Vector2, tip: Vector2, humps: int, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([base, tip, base + (tip - base).orthogonal() * 0.15]), col)
	for i in range(humps + 1):
		var t := float(i) / humps
		ci.draw_circle(base.lerp(tip, t), lerpf(3.0, 1.2, t), col)


## Rounded-corner rectangle (for panels/bodies).
static func round_rect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	ci.draw_rect(Rect2(x + rad, y, w - rad * 2, h), col)
	ci.draw_rect(Rect2(x, y + rad, w, h - rad * 2), col)
	ci.draw_circle(Vector2(x + rad, y + rad), rad, col)
	ci.draw_circle(Vector2(x + w - rad, y + rad), rad, col)
	ci.draw_circle(Vector2(x + rad, y + h - rad), rad, col)
	ci.draw_circle(Vector2(x + w - rad, y + h - rad), rad, col)
