## HeroSprite.gd
## A purpose-built pixel-art protagonist for "O Eco de Core-9": a hooded scrap
## scavenger with a glowing cyan visor, a rust scarf, a worn teal jumpsuit and a
## salvage backpack. Drawn deliberately (not procedurally noisy) at a small bold
## resolution so it reads cleanly against the chunky world, with a cohesive
## limited palette + a dark contour. Returns the SAME frame dict shape as the old
## CharacterComposer ({ idle, walk1, walk2, jump, mine1, mine2, h }) so Player.gd
## needs only to swap the source. Faces RIGHT; Player flips for left.
class_name HeroSprite

const W := 24
const H := 34

# ── Palette (cohesive scavenger) ──────────────────────────────────────────────
const OUTLINE  := Color(0.05, 0.07, 0.10)
const HOOD_D   := Color(0.11, 0.17, 0.20)
const HOOD     := Color(0.17, 0.27, 0.30)
const HOOD_L   := Color(0.27, 0.40, 0.43)
const SUIT_D   := Color(0.13, 0.22, 0.25)
const SUIT     := Color(0.21, 0.34, 0.38)
const SUIT_L   := Color(0.31, 0.48, 0.52)
const SCARF    := Color(0.76, 0.35, 0.17)
const SCARF_L  := Color(0.90, 0.50, 0.25)
const BOOT     := Color(0.09, 0.13, 0.16)
const PACK     := Color(0.17, 0.26, 0.29)
const PACK_D   := Color(0.10, 0.16, 0.19)
const GLOVE    := Color(0.15, 0.21, 0.24)
const VISOR    := Color(0.45, 1.5, 1.8)    # cyan, mildly HDR (gentle bloom, not a white block)
const VISOR_HI := Color(0.95, 2.1, 2.4)
const CHEST    := Color(0.45, 1.7, 2.0)    # chest tech light

const POSES := {
	"idle":  { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(0, 0),  "bob": 0 },
	"walk1": { "legf": Vector2i(2, 0),  "legb": Vector2i(-2, 0), "arm": Vector2i(1, 1),  "bob": -1 },
	"walk2": { "legf": Vector2i(-2, 0), "legb": Vector2i(2, 0),  "arm": Vector2i(-1, 0), "bob": -1 },
	"jump":  { "legf": Vector2i(2, -2), "legb": Vector2i(-2, -1),"arm": Vector2i(1, -5), "bob": -2 },
	"mine1": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(2, -7), "bob": 0 },
	"mine2": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(4, 4),  "bob": 1 },
}


static func compose() -> Dictionary:
	var out := { "h": H }
	for pose_name in POSES:
		out[pose_name] = ImageTexture.create_from_image(_render(POSES[pose_name]))
	return out


# ── Raster helpers ─────────────────────────────────────────────────────────────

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


# ── Body parts (facing right; light from upper-left) ──────────────────────────

static func _leg(img: Image, base_x: int, dy: int, back: bool) -> void:
	var pants := SUIT_D if back else SUIT
	_rect(img, base_x, 24 + dy, 3, 5, pants)        # thigh/shin
	_rect(img, base_x, 29 + dy, 4, 3, BOOT)         # boot (toe points right)


static func _render(p: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var bob: int = p["bob"]
	var lf: Vector2i = p["legf"]
	var lb: Vector2i = p["legb"]
	var arm: Vector2i = p["arm"]

	# Salvage backpack (behind the body).
	_rect(img, 3, 14 + bob, 4, 9, PACK_D)
	_rect(img, 4, 15 + bob, 3, 7, PACK)
	_rect(img, 4, 17 + bob, 3, 1, PACK_D)           # strap seam
	_px(img, 5, 13 + bob, SCARF)                    # bedroll strap

	# Legs (back first).
	_leg(img, 8 + lb.x, lb.y + bob, true)
	_leg(img, 12 + lf.x, lf.y + bob, false)

	# Torso (jumpsuit).
	_rect(img, 7, 14 + bob, 9, 10, SUIT)
	_rect(img, 7, 14 + bob, 2, 10, SUIT_L)          # lit back edge
	_rect(img, 14, 14 + bob, 2, 10, SUIT_D)         # shaded front edge
	_rect(img, 7, 22 + bob, 9, 2, SUIT_D)           # belt/hip shade
	_limb(img, Vector2i(8, 15 + bob), Vector2i(15, 20 + bob), 0, SUIT_D)  # chest strap
	_disc(img, 13, 17 + bob, 1, CHEST)              # chest tech light

	# Scarf around the collar.
	_rect(img, 6, 12 + bob, 10, 2, SCARF)
	_rect(img, 6, 12 + bob, 10, 1, SCARF_L)
	_px(img, 6, 14 + bob, SCARF)                    # loose tail
	_px(img, 5, 15 + bob, SCARF)

	# Hood / head.
	_rect(img, 6, 4 + bob, 11, 9, HOOD)
	_rect(img, 6, 4 + bob, 11, 2, HOOD_L)           # top-lit crown
	_rect(img, 6, 4 + bob, 2, 9, HOOD_L)            # lit back
	_rect(img, 15, 5 + bob, 2, 8, HOOD_D)           # shaded front
	_px(img, 6, 4 + bob, Color(0, 0, 0, 0))         # round the corners
	_px(img, 16, 4 + bob, Color(0, 0, 0, 0))
	_px(img, 16, 12 + bob, Color(0, 0, 0, 0))
	_rect(img, 8, 11 + bob, 7, 2, HOOD_D)           # jaw / breather shadow
	# Sleek glowing visor slit (front-facing) — a thin cyan band, not a big block.
	_rect(img, 8, 8 + bob, 8, 2, VISOR)
	_rect(img, 9, 8 + bob, 3, 1, VISOR_HI)          # brighter scan segment
	_px(img, 14, 8 + bob, VISOR_HI)                 # forward glint
	_rect(img, 8, 7 + bob, 8, 1, HOOD_D)            # visor brow shadow

	# Front arm + gloved hand (holds the tool — drawn by Player as _held).
	var shoulder := Vector2i(14, 15 + bob)
	var hand := Vector2i(16 + arm.x, 21 + bob + arm.y)
	_limb(img, shoulder, hand, 1, SUIT)
	_limb(img, shoulder, Vector2i(shoulder.x, shoulder.y + 2), 1, SUIT_L)  # shoulder cap
	_disc(img, hand.x, hand.y, 1, GLOVE)            # hand

	_outline(img)
	return img


## Dark 1px contour around the silhouette + a faint lit rim on the upper-left, so
## the character pops against busy backgrounds.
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
				dst.set_pixel(x, y, Color(0.34, 0.42, 0.5, 0.9) if lit else OUTLINE)
	img.copy_from(dst)
