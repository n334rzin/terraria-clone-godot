## HeroRonin.gd
## The player's protagonist sprite — a KOF-inspired look the player chose: crimson
## hair with a fringe over one eye + spike, a cropped black bolero with a popped
## white collar and three gold studs, an open-chest V, a long split white coat-tail
## and coloured pants + flared boots. Original art at the townsfolk size (24x34).
##
## compose(sel) returns the full pose set ({idle,walk1,walk2,jump,mine1,mine2,h}) —
## the same shape Player/NPC consume — driven by a per-region palette SELECTION so
## the customiser can recolour every region (hair / collar+tail / jacket / pants+
## boots / skin). resolve(sel) maps indices to colours.
class_name HeroRonin

const W := 24
const H := 34
const OUTLINE := Color(0.05, 0.05, 0.07)
const GOLD := Color(0.87, 0.70, 0.28)
const SOLE := Color(0.06, 0.06, 0.09)

# ── Per-region palettes (the customiser cycles an index into each) ──────────────
const HAIR := [
	Color(0.82, 0.13, 0.13),   # carmesim
	Color(0.80, 0.82, 0.88),   # prata
	Color(0.16, 0.13, 0.18),   # corvo (preto)
	Color(0.86, 0.68, 0.30),   # loiro
	Color(0.40, 0.26, 0.14),   # castanho
	Color(0.20, 0.70, 0.66),   # turquesa
	Color(0.56, 0.30, 0.72),   # violeta
	Color(0.93, 0.93, 0.96),   # branco
]
const COAT := [
	Color(0.93, 0.91, 0.85),   # branco
	Color(0.86, 0.80, 0.62),   # creme
	Color(0.32, 0.34, 0.40),   # grafite
	Color(0.72, 0.18, 0.20),   # carmim
	Color(0.24, 0.36, 0.62),   # azul
	Color(0.47, 0.67, 0.83),   # céu
]
const JACKET := [
	Color(0.13, 0.13, 0.16),   # preto
	Color(0.14, 0.18, 0.30),   # marinho
	Color(0.31, 0.10, 0.14),   # vinho
	Color(0.13, 0.24, 0.16),   # floresta
	Color(0.25, 0.26, 0.30),   # chumbo
	Color(0.25, 0.13, 0.31),   # ameixa
]
const TRIM := [
	Color(0.66, 0.10, 0.12),   # vermelho
	Color(0.18, 0.34, 0.60),   # azul
	Color(0.16, 0.43, 0.25),   # verde
	Color(0.41, 0.18, 0.53),   # roxo
	Color(0.66, 0.50, 0.16),   # dourado
	Color(0.18, 0.19, 0.23),   # grafite
	Color(0.12, 0.47, 0.47),   # turquesa
]
const SKIN := [
	Color(0.92, 0.76, 0.62),
	Color(0.86, 0.67, 0.51),
	Color(0.76, 0.57, 0.42),
	Color(0.62, 0.44, 0.30),
	Color(0.47, 0.33, 0.22),
	Color(0.34, 0.24, 0.18),
]

const SLOTS := ["hair", "coat", "jacket", "trim", "skin"]
const SLOT_LABELS := {
	"hair": "Cabelo", "coat": "Gola / Capa", "jacket": "Jaqueta",
	"trim": "Calça / Botas", "skin": "Pele",
}
const COUNTS := { "hair": 8, "coat": 6, "jacket": 6, "trim": 7, "skin": 6 }
const DEFAULT_SEL := { "hair": 0, "coat": 0, "jacket": 0, "trim": 0, "skin": 2 }

# ── Animation poses (leg/arm offsets + body bob) ────────────────────────────────
const POSES := {
	"idle":  { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(0, 0),  "bob": 0 },
	"walk1": { "legf": Vector2i(2, 0),  "legb": Vector2i(-2, 0), "arm": Vector2i(1, 1),  "bob": -1 },
	"walk2": { "legf": Vector2i(-2, 0), "legb": Vector2i(2, 0),  "arm": Vector2i(-1, 0), "bob": 0 },
	"jump":  { "legf": Vector2i(2, -2), "legb": Vector2i(-2, -1),"arm": Vector2i(1, -5), "bob": -1 },
	"mine1": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(2, -6), "bob": 0 },
	"mine2": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(3, 3),  "bob": 1 },
}


# ── Public API ───────────────────────────────────────────────────────────────────

## Three flavours the player picked, as palette selections (for the picker gallery).
static func presets() -> Array:
	return [
		{ "id": "carmesim", "label": "Carmesim", "sel": { "hair": 0, "coat": 0, "jacket": 0, "trim": 0, "skin": 2 } },
		{ "id": "prata",    "label": "Prata",    "sel": { "hair": 1, "coat": 0, "jacket": 0, "trim": 1, "skin": 1 } },
		{ "id": "corvo",    "label": "Corvo",    "sel": { "hair": 2, "coat": 2, "jacket": 0, "trim": 0, "skin": 2 } },
	]


## Map a per-slot index selection to concrete region colours.
static func resolve(sel: Dictionary) -> Dictionary:
	return {
		"hair":   HAIR[clampi(int(sel.get("hair", 0)), 0, HAIR.size() - 1)],
		"coat":   COAT[clampi(int(sel.get("coat", 0)), 0, COAT.size() - 1)],
		"jacket": JACKET[clampi(int(sel.get("jacket", 0)), 0, JACKET.size() - 1)],
		"trim":   TRIM[clampi(int(sel.get("trim", 0)), 0, TRIM.size() - 1)],
		"skin":   SKIN[clampi(int(sel.get("skin", 2)), 0, SKIN.size() - 1)],
	}


## Full pose set for Player/NPC (same contract as HeroSprite/CharacterComposer).
static func compose(sel := {}) -> Dictionary:
	var kit := resolve(sel)
	var out := { "h": H }
	for pose_name in POSES:
		out[pose_name] = ImageTexture.create_from_image(_render(POSES[pose_name], kit))
	return out


## Idle texture only (for menu previews / pickers).
static func texture(sel := {}) -> Texture2D:
	return ImageTexture.create_from_image(_render(POSES["idle"], resolve(sel)))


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


# ── Render one pose ───────────────────────────────────────────────────────────────

static func _render(pose: Dictionary, kit: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_draw(img, kit, pose)
	_outline(img)
	return img


static func _draw(img: Image, kit: Dictionary, pose: Dictionary) -> void:
	var b: int = pose["bob"]
	var lf: Vector2i = pose["legf"]
	var lb: Vector2i = pose["legb"]
	var am: Vector2i = pose["arm"]

	var hair: Color = kit["hair"]
	var hair_l := hair.lightened(0.24)
	var hair_d := hair.darkened(0.34)
	var coat: Color = kit["coat"]
	var coat_d := coat.darkened(0.18)
	var trim: Color = kit["trim"]
	var trim_l := trim.lightened(0.22)
	var trim_d := trim.darkened(0.28)
	var skin: Color = kit["skin"]
	var skin_l := skin.lightened(0.14)
	var skin_d := skin.darkened(0.22)
	var blk: Color = kit["jacket"]
	var blk_l := blk.lightened(0.16)
	var blk_d := blk.darkened(0.30)

	# ── Back arm (black sleeve, behind everything, on the left) ──────────────────
	_rect(img, 6, 16 + b, 2, 6, blk_d)
	_rect(img, 6, 21 + b, 2, 1, coat)
	_disc(img, 7, 23 + b, 1, skin_d)

	# ── Coloured legs + flared boots ─────────────────────────────────────────────
	_rect(img, 9 + lb.x, 23 + lb.y + b, 2, 6, trim_d)            # back leg
	_rect(img, 13 + lf.x, 23 + lf.y + b, 3, 6, trim)            # front leg
	_rect(img, 13 + lf.x, 23 + lf.y + b, 1, 6, trim_l)
	_rect(img, 8 + lb.x, 28 + lb.y + b, 4, 4, trim_d)          # back boot
	_rect(img, 8 + lb.x, 28 + lb.y + b, 4, 1, trim_d.lightened(0.22))
	_rect(img, 8 + lb.x, 31 + lb.y + b, 4, 1, SOLE)
	_rect(img, 13 + lf.x, 28 + lf.y + b, 5, 4, trim)           # front boot
	_rect(img, 13 + lf.x, 28 + lf.y + b, 5, 1, trim_l)
	_rect(img, 13 + lf.x, 31 + lf.y + b, 5, 1, SOLE)

	# ── White coat-tail down the front (split to a point) ────────────────────────
	_rect(img, 10, 21 + b, 5, 8, coat)
	_rect(img, 10, 21 + b, 1, 8, coat.lightened(0.06))
	_rect(img, 14, 21 + b, 1, 8, coat_d)
	_px(img, 12, 24 + b, coat_d)
	_px(img, 12, 27 + b, coat_d)
	_rect(img, 11, 29 + b, 3, 1, coat_d)
	_px(img, 12, 30 + b, coat_d)
	_px(img, 9, 22 + b, trim_d)
	_px(img, 15, 22 + b, trim_d)

	# ── Black bolero jacket (cropped at the waist) ───────────────────────────────
	_rect(img, 8, 15 + b, 9, 6, blk)
	_rect(img, 8, 15 + b, 2, 6, blk_l)
	_rect(img, 15, 15 + b, 2, 6, blk_d)
	_px(img, 12, 16 + b, GOLD)                  # three gold studs
	_px(img, 12, 18 + b, GOLD)
	_px(img, 12, 20 + b, GOLD)

	# ── Popped white collar: two wings flanking a skin chest V ───────────────────
	_rect(img, 7, 12 + b, 3, 2, coat)
	_px(img, 6, 12 + b, coat)
	_px(img, 9, 14 + b, coat)
	_rect(img, 14, 12 + b, 3, 2, coat_d)
	_px(img, 17, 12 + b, coat_d)
	_px(img, 14, 14 + b, coat_d)
	_rect(img, 11, 13 + b, 3, 3, skin)
	_px(img, 12, 15 + b, skin_d)

	# ── Neck + slim choker ───────────────────────────────────────────────────────
	_rect(img, 11, 11 + b, 3, 1, skin_d)
	_rect(img, 10, 12 + b, 5, 1, Color(0.10, 0.10, 0.12))

	# ── Head: face ────────────────────────────────────────────────────────────────
	_rect(img, 8, 5 + b, 8, 7, skin)
	_rect(img, 8, 5 + b, 8, 2, skin_l)
	_rect(img, 14, 6 + b, 2, 5, skin_d)
	_px(img, 8, 11 + b, Color(0, 0, 0, 0))
	_px(img, 15, 11 + b, Color(0, 0, 0, 0))

	# ── Hair: crown + diagonal fringe over the right eye + spike ─────────────────
	_rect(img, 7, 2 + b, 9, 4, hair)
	_rect(img, 7, 2 + b, 9, 1, hair_l)
	_px(img, 7, 2 + b, Color(0, 0, 0, 0))
	_px(img, 15, 2 + b, Color(0, 0, 0, 0))
	_rect(img, 7, 5 + b, 2, 3, hair)            # left sideburn
	_rect(img, 12, 5 + b, 4, 3, hair)           # upper fringe
	_rect(img, 13, 8 + b, 3, 2, hair)           # lower fringe over the right eye
	_px(img, 15, 10 + b, hair)                  # spike point
	_px(img, 15, 11 + b, hair_d)
	_px(img, 12, 5 + b, hair_l)
	_px(img, 14, 4 + b, hair_l)
	_px(img, 13, 7 + b, hair_d)
	# visible left eye + stern brow
	_px(img, 9, 7 + b, hair_d)
	_rect(img, 9, 8 + b, 2, 1, OUTLINE)
	_px(img, 9, 8 + b, Color(0.72, 0.76, 0.82))
	_px(img, 11, 9 + b, skin_d)                 # nose
	_px(img, 10, 10 + b, skin_d)                # mouth

	# ── Front arm (over the jacket); hand position swings with the pose ──────────
	var sh := Vector2i(16, 16 + b)
	var hd := Vector2i(16 + am.x, 22 + b + am.y)
	_limb(img, sh, hd, 1, blk)
	_px(img, sh.x, sh.y, blk_l)
	_rect(img, hd.x - 1, hd.y - 1, 2, 2, coat)  # turned-back white cuff
	_rect(img, hd.x - 1, hd.y + 1, 2, 2, skin)  # hand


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
