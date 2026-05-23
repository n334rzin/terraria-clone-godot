## Art.gd
## Drawing helpers for the game's creatures. Everything rasterizes onto a coarse
## pixel grid (PX world-units per art-pixel) and draws axis-aligned squares, so
## the procedural creatures read as chunky PIXEL-ART that matches the 16px blocky
## world — instead of smooth vector shapes that clash with it.
## Function signatures are kept stable so Enemy.gd / Boss.gd need no changes.
class_name Art

const PX := 2.0   # size of one "art pixel" in world units


static func _snap(v: float) -> float:
	return floorf(v / PX) * PX


## Filled pixel square at a grid cell covering world point (x, y).
static func _px(ci: CanvasItem, x: float, y: float, col: Color) -> void:
	ci.draw_rect(Rect2(_snap(x), _snap(y), PX, PX), col)


## Pixel-rasterized filled ellipse.
static func pellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	rx = maxf(rx, PX * 0.5)
	ry = maxf(ry, PX * 0.5)
	var gx := _snap(c.x - rx)
	while gx <= c.x + rx:
		var gy := _snap(c.y - ry)
		while gy <= c.y + ry:
			var nx := (gx + PX * 0.5 - c.x) / rx
			var ny := (gy + PX * 0.5 - c.y) / ry
			if nx * nx + ny * ny <= 1.0:
				ci.draw_rect(Rect2(gx, gy, PX, PX), col)
			gy += PX
		gx += PX


static func pcircle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	pellipse(ci, c, r, r, col)


## Pixel-rasterized thick segment (for limbs / wings).
static func pline(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var steps := maxi(1, int(a.distance_to(b) / PX) + 1)
	for i in range(steps + 1):
		pcircle(ci, a.lerp(b, float(i) / steps), w * 0.5, col)


# ── Public API (stable signatures) ─────────────────────────────────────────────

static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, _seg: int = 22) -> void:
	pellipse(ci, c, rx, ry, col)


static func limb(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	pline(ci, a, b, w, col)


## Cute eye: white sclera, dark pupil looking toward `look`, plus a highlight.
static func eye(ci: CanvasItem, pos: Vector2, r: float, look: Vector2, pupil: Color = Color(0.08, 0.08, 0.14)) -> void:
	pcircle(ci, pos, r, Color(0.98, 0.98, 1.0))
	var p := pos + look.normalized() * r * 0.4 if look.length() > 0.01 else pos
	pcircle(ci, p, maxf(r * 0.55, PX), pupil)
	_px(ci, p.x - r * 0.3, p.y - r * 0.3, Color(1, 1, 1, 0.95))


## A glowing eye (HDR colour so it blooms).
static func glow_eye(ci: CanvasItem, pos: Vector2, r: float, col: Color) -> void:
	pcircle(ci, pos, r * 1.5, Color(col.r, col.g, col.b, 0.22))
	pcircle(ci, pos, r, col)
	_px(ci, pos.x - r * 0.3, pos.y - r * 0.3, Color(1, 1, 1, 0.9))


## Scalloped wing made of overlapping pixel blobs (bat / demon).
static func wing(ci: CanvasItem, base: Vector2, tip: Vector2, humps: int, col: Color) -> void:
	for i in range(humps + 1):
		var t := float(i) / humps
		pcircle(ci, base.lerp(tip, t), lerpf(3.0, 1.2, t), col)


## Rounded-corner rectangle, pixel-rasterized (panels / chassis).
static func round_rect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	ci.draw_rect(Rect2(_snap(x + rad), _snap(y), _snap(w - rad * 2) + PX, _snap(h) + PX), col)
	ci.draw_rect(Rect2(_snap(x), _snap(y + rad), _snap(w) + PX, _snap(h - rad * 2) + PX), col)
	pcircle(ci, Vector2(x + rad, y + rad), rad, col)
	pcircle(ci, Vector2(x + w - rad, y + rad), rad, col)
	pcircle(ci, Vector2(x + rad, y + h - rad), rad, col)
	pcircle(ci, Vector2(x + w - rad, y + h - rad), rad, col)
