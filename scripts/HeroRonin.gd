## HeroRonin.gd
## Protagonist sprite inspired by the KOF "Iori" look the player picked as a
## reference: crimson hair with a long fringe over one eye, a cropped BLACK bolero
## jacket with a big popped WHITE collar (open chest), three gold studs, a neck
## choker, a long split WHITE coat-tail down the front and RED pants + flared red
## boots. Original art (not a copy) at the townsfolk size (24x34) so it drops into
## the game at the same scale as the NPCs but with a striking, distinct silhouette.
## render(kit) -> idle Image; kit swaps the hair/coat palette for customiser picks.
class_name HeroRonin

const W := 24
const H := 34
const OUTLINE := Color(0.05, 0.05, 0.07)


static func kits() -> Array:
	return [
		{ "id": "carmesim", "label": "Carmesim", "hair": Color(0.82, 0.13, 0.13),
		  "coat": Color(0.93, 0.91, 0.85), "trim": Color(0.66, 0.10, 0.12) },
		{ "id": "prata", "label": "Prata", "hair": Color(0.80, 0.82, 0.88),
		  "coat": Color(0.90, 0.90, 0.93), "trim": Color(0.26, 0.40, 0.62) },
		{ "id": "corvo", "label": "Corvo", "hair": Color(0.16, 0.13, 0.18),
		  "coat": Color(0.22, 0.22, 0.27), "trim": Color(0.70, 0.16, 0.16) },
	]


static func render(kit: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_draw(img, kit)
	_outline(img)
	return img


static func texture(kit: Dictionary) -> Texture2D:
	return ImageTexture.create_from_image(render(kit))


# ── Raster helpers ──────────────────────────────────────────────────────────────

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(h):
		for i in range(w):
			_px(img, x + i, y + j, c)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				_px(img, x, y, c)

static func _limb(img: Image, a: Vector2i, b: Vector2i, half: int, c: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	if steps == 0:
		steps = 1
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var x := int(round(lerpf(float(a.x), float(b.x), t)))
		var y := int(round(lerpf(float(a.y), float(b.y), t)))
		_rect(img, x - half, y - half, half * 2 + 1, half * 2 + 1, c)


# ── Render ──────────────────────────────────────────────────────────────────────

static func _draw(img: Image, kit: Dictionary) -> void:
	var hair: Color = kit["hair"]
	var hair_l := hair.lightened(0.24)
	var hair_d := hair.darkened(0.34)
	var coat: Color = kit["coat"]               # white tail + collar
	var coat_d := coat.darkened(0.18)
	var trim: Color = kit["trim"]               # red pants/boots (or biome trim)
	var trim_l := trim.lightened(0.22)
	var trim_d := trim.darkened(0.28)
	var skin := Color(0.86, 0.67, 0.51)
	var skin_l := skin.lightened(0.14)
	var skin_d := skin.darkened(0.22)
	var blk := Color(0.13, 0.13, 0.16)          # black bolero jacket
	var blk_l := Color(0.25, 0.25, 0.30)
	var gold := Color(0.87, 0.70, 0.28)
	var sole := Color(0.06, 0.06, 0.09)

	var blk_d := blk.darkened(0.30)

	# ── Back arm (black sleeve, behind everything, on the left) ──────────────────
	_rect(img, 6, 16, 2, 6, blk_d)
	_rect(img, 6, 21, 2, 1, coat)               # white cuff
	_disc(img, 7, 23, 1, skin_d)                # back hand (shaded)

	# ── Red legs + flared boots ──────────────────────────────────────────────────
	_rect(img, 9, 23, 2, 6, trim_d)             # back leg
	_rect(img, 13, 23, 3, 6, trim)              # front leg
	_rect(img, 13, 23, 1, 6, trim_l)
	_rect(img, 8, 28, 4, 4, trim_d)             # back boot
	_rect(img, 8, 28, 4, 1, trim_d.lightened(0.22))
	_rect(img, 8, 31, 4, 1, sole)
	_rect(img, 13, 28, 5, 4, trim)              # front boot
	_rect(img, 13, 28, 5, 1, trim_l)            # folded cuff
	_rect(img, 13, 31, 5, 1, sole)              # sole

	# ── White coat-tail down the front (clean, split to a point) ─────────────────
	_rect(img, 10, 21, 5, 8, coat)
	_rect(img, 10, 21, 1, 8, coat.lightened(0.06))   # lit left
	_rect(img, 14, 21, 1, 8, coat_d)                 # shaded right
	_px(img, 12, 24, coat_d)                    # subtle seam (NOT gold)
	_px(img, 12, 27, coat_d)
	_rect(img, 11, 29, 3, 1, coat_d)            # taper
	_px(img, 12, 30, coat_d)                    # point
	_px(img, 9, 22, trim_d)                     # red lining peeking
	_px(img, 15, 22, trim_d)

	# ── Black bolero jacket (cropped at the waist) ───────────────────────────────
	_rect(img, 8, 15, 9, 6, blk)
	_rect(img, 8, 15, 2, 6, blk_l)              # lit left
	_rect(img, 15, 15, 2, 6, blk_d)             # shaded right
	_px(img, 12, 16, gold)                      # three gold studs, on the black
	_px(img, 12, 18, gold)
	_px(img, 12, 20, gold)

	# ── Popped WHITE collar: two clean wings flanking a skin chest V ─────────────
	_rect(img, 7, 12, 3, 2, coat)               # left wing (lit)
	_px(img, 6, 12, coat)
	_px(img, 9, 14, coat)
	_rect(img, 14, 12, 3, 2, coat_d)            # right wing (shaded)
	_px(img, 17, 12, coat_d)
	_px(img, 14, 14, coat_d)
	_rect(img, 11, 13, 3, 3, skin)              # open chest in the V
	_px(img, 12, 15, skin_d)

	# ── Neck + slim choker ───────────────────────────────────────────────────────
	_rect(img, 11, 11, 3, 1, skin_d)
	_rect(img, 10, 12, 5, 1, Color(0.10, 0.10, 0.12))

	# ── Head: face ────────────────────────────────────────────────────────────────
	_rect(img, 8, 5, 8, 7, skin)                # face y5..11
	_rect(img, 8, 5, 8, 2, skin_l)              # forehead light
	_rect(img, 14, 6, 2, 5, skin_d)             # shaded right cheek
	_px(img, 8, 11, Color(0, 0, 0, 0))          # round the jaw
	_px(img, 15, 11, Color(0, 0, 0, 0))

	# ── Crimson hair: crown + big asymmetric fringe over the right eye + spike ───
	_rect(img, 7, 2, 9, 4, hair)                # crown y2..5
	_rect(img, 7, 2, 9, 1, hair_l)
	_px(img, 7, 2, Color(0, 0, 0, 0))           # round crown corners
	_px(img, 15, 2, Color(0, 0, 0, 0))
	_rect(img, 7, 5, 2, 3, hair)                # left sideburn
	# fringe: a clean diagonal sweep — short near centre, long over the right eye, ending in a spike
	_rect(img, 12, 5, 4, 3, hair)               # upper fringe
	_rect(img, 13, 8, 3, 2, hair)               # lower part, covering the right eye
	_px(img, 15, 10, hair)                      # spike point
	_px(img, 15, 11, hair_d)
	_px(img, 12, 5, hair_l)                     # highlights
	_px(img, 14, 4, hair_l)
	_px(img, 13, 7, hair_d)                     # strand shade
	# visible LEFT eye + stern brow (right eye hidden by the fringe)
	_px(img, 9, 7, hair_d)                      # brow
	_rect(img, 9, 8, 2, 1, OUTLINE)             # eye
	_px(img, 9, 8, Color(0.72, 0.76, 0.82))     # catchlight
	_px(img, 11, 9, skin_d)                     # nose
	_px(img, 10, 10, skin_d)                    # mouth (subtle)

	# ── Front arm (over the jacket), hanging at the right side ───────────────────
	_rect(img, 16, 15, 2, 6, blk)               # black sleeve
	_rect(img, 16, 15, 1, 6, blk_l)
	_rect(img, 16, 20, 2, 2, coat)              # turned-back white cuff
	_rect(img, 16, 22, 2, 2, skin)              # hand


# ── Dark contour + faint upper-left lit rim ───────────────────────────────────────
static func _outline(img: Image) -> void:
	var dst := img.duplicate()
	for y in range(H):
		for x in range(W):
			if img.get_pixel(x, y).a >= 0.5:
				continue
			var touch := false
			var lit := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < W and ny < H and img.get_pixel(nx, ny).a >= 0.5:
					touch = true
					if d.x < 0 or d.y < 0:
						lit = true
			if touch:
				dst.set_pixel(x, y, Color(0.40, 0.44, 0.52, 0.85) if lit else OUTLINE)
	img.copy_from(dst)
