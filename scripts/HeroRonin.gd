## HeroRonin.gd
## The player's protagonist sprite — a modular pixel-art paper-doll at the townsfolk
## size (24x34). The default look is the KOF-inspired hero the player chose (crimson
## fringe, black bolero + popped white collar, white coat-tail, red boots), but every
## region now has multiple STYLES as well as colours so the customiser can change the
## hair, top, pants and shoes independently:
##   hairstyle: franja / espetado / rabo / curto / moicano / longo
##   top:       bolero / jaqueta / moletom / colete / camiseta / sobretudo
##   pants:     justa / larga / bermuda / saia
##   shoes:     botas / tenis / sapato / sandalia
## compose(sel) returns the full pose set ({idle,walk1,walk2,jump,mine1,mine2,h}).
class_name HeroRonin

const W := 24
const H := 34
const OUTLINE := Color(0.05, 0.05, 0.07)
const GOLD := Color(0.87, 0.70, 0.28)
const SOLE := Color(0.06, 0.06, 0.09)
const WHITE := Color(0.93, 0.91, 0.85)

# ── Colour palettes (the customiser cycles an index into each) ─────────────────
const HAIR := [
	Color(0.82, 0.13, 0.13), Color(0.80, 0.82, 0.88), Color(0.16, 0.13, 0.18),
	Color(0.86, 0.68, 0.30), Color(0.40, 0.26, 0.14), Color(0.20, 0.70, 0.66),
	Color(0.56, 0.30, 0.72), Color(0.93, 0.93, 0.96),
]
const CLOTH := [   # top / jacket colour
	Color(0.14, 0.14, 0.17), Color(0.15, 0.20, 0.34), Color(0.33, 0.11, 0.15),
	Color(0.14, 0.27, 0.18), Color(0.27, 0.28, 0.33), Color(0.27, 0.14, 0.34),
]
const TRIM := [   # pants / boots colour
	Color(0.66, 0.10, 0.12), Color(0.18, 0.34, 0.60), Color(0.16, 0.43, 0.25),
	Color(0.41, 0.18, 0.53), Color(0.66, 0.50, 0.16), Color(0.18, 0.19, 0.23),
	Color(0.12, 0.47, 0.47),
]
const SKIN := [
	Color(0.92, 0.76, 0.62), Color(0.86, 0.67, 0.51), Color(0.76, 0.57, 0.42),
	Color(0.62, 0.44, 0.30), Color(0.47, 0.33, 0.22), Color(0.34, 0.24, 0.18),
]

# ── Customiser slots ────────────────────────────────────────────────────────────
const SLOTS := ["cabelo", "corcabelo", "roupa", "corroupa", "calca", "corcalca", "sapato", "pele"]
const SLOT_LABELS := {
	"cabelo": "Cabelo", "corcabelo": "Cor do cabelo", "roupa": "Roupa",
	"corroupa": "Cor da roupa", "calca": "Calça", "corcalca": "Cor da calça",
	"sapato": "Sapato", "pele": "Pele",
}
const COUNTS := {
	"cabelo": 6, "corcabelo": 8, "roupa": 6, "corroupa": 6,
	"calca": 4, "corcalca": 7, "sapato": 4, "pele": 6,
}
const DEFAULT_SEL := {
	"cabelo": 0, "corcabelo": 0, "roupa": 0, "corroupa": 0,
	"calca": 0, "corcalca": 0, "sapato": 0, "pele": 2,
}

const POSES := {
	"idle":  { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(0, 0),  "bob": 0 },
	"walk1": { "legf": Vector2i(2, 0),  "legb": Vector2i(-2, 0), "arm": Vector2i(1, 1),  "bob": -1 },
	"walk2": { "legf": Vector2i(-2, 0), "legb": Vector2i(2, 0),  "arm": Vector2i(-1, 0), "bob": 0 },
	"jump":  { "legf": Vector2i(2, -2), "legb": Vector2i(-2, -1),"arm": Vector2i(1, -5), "bob": -1 },
	# A three-step overhead chop (wind-up → strike → follow-through). The Player drives
	# the frame index from the swing progress so the body stays in sync with the held
	# weapon's arc instead of looping/flickering.
	"mine1": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(-2, -8), "bob": 0 },
	"mine2": { "legf": Vector2i(1, 0),  "legb": Vector2i(-1, 0), "arm": Vector2i(4, -2),  "bob": 0 },
	"mine3": { "legf": Vector2i(1, 0),  "legb": Vector2i(-1, 0), "arm": Vector2i(5, 6),   "bob": 1 },
	# Treading water — two alternating paddle frames. The body stays upright (the pose
	# system only offsets limbs/bob); the legs scissor front/back and the front arm
	# sweeps up-forward then pulls down-back, with the bob rocking the opposite way so
	# it reads as a buoyant paddle/kick.
	"swim":  { "legf": Vector2i(3, 1),  "legb": Vector2i(-3, -1), "arm": Vector2i(3, -4), "bob": -1 },
	"swim2": { "legf": Vector2i(-3, -1),"legb": Vector2i(3, 1),   "arm": Vector2i(4, 5),  "bob": 1 },
}


# ── Public API ───────────────────────────────────────────────────────────────────

static func presets() -> Array:
	return [
		{ "id": "carmesim", "label": "Carmesim", "sel": _sel(0, 0, 0, 0, 0, 0, 0, 2) },
		{ "id": "espetado", "label": "Espetado", "sel": _sel(1, 3, 1, 1, 0, 1, 1, 1) },
		{ "id": "rabo",     "label": "Batedora", "sel": _sel(2, 4, 3, 3, 1, 2, 0, 2) },
	]


static func _sel(cab: int, cc: int, rp: int, cr: int, cl: int, ccl: int, sp: int, pl: int) -> Dictionary:
	return { "cabelo": cab, "corcabelo": cc, "roupa": rp, "corroupa": cr, "calca": cl, "corcalca": ccl, "sapato": sp, "pele": pl }


static func resolve(sel: Dictionary) -> Dictionary:
	return {
		"hairstyle": clampi(int(sel.get("cabelo", 0)), 0, COUNTS["cabelo"] - 1),
		"hair":      HAIR[clampi(int(sel.get("corcabelo", 0)), 0, HAIR.size() - 1)],
		"top":       clampi(int(sel.get("roupa", 0)), 0, COUNTS["roupa"] - 1),
		"jacket":    CLOTH[clampi(int(sel.get("corroupa", 0)), 0, CLOTH.size() - 1)],
		"pants":     clampi(int(sel.get("calca", 0)), 0, COUNTS["calca"] - 1),
		"trim":      TRIM[clampi(int(sel.get("corcalca", 0)), 0, TRIM.size() - 1)],
		"shoes":     clampi(int(sel.get("sapato", 0)), 0, COUNTS["sapato"] - 1),
		"skin":      SKIN[clampi(int(sel.get("pele", 2)), 0, SKIN.size() - 1)],
	}


static func compose(sel := {}) -> Dictionary:
	var kit := resolve(sel)
	var out := { "h": H }
	for pose_name in POSES:
		out[pose_name] = ImageTexture.create_from_image(_render(POSES[pose_name], kit))
	return out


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
	var trim: Color = kit["trim"]
	var skin: Color = kit["skin"]
	var jac: Color = kit["jacket"]
	var top: int = kit["top"]
	# Collar / coat-tail accent: iconic off-white for the bolero & long coat, else a
	# light tint of the garment so trims still read.
	var accent: Color = WHITE if (top == 0 or top == 5) else jac.lightened(0.34)

	# Sleeve treatment per top: most are long; the t-shirt bares the forearm; the
	# vest shows shirt-coloured (accent) sleeves.
	var sleeve: Color = jac
	var short_sleeve := false
	if top == 3:
		sleeve = accent
	elif top == 4:
		short_sleeve = true

	# ── Back arm (behind everything) ─────────────────────────────────────────────
	_rect(img, 6, 16 + b, 2, 6, sleeve.darkened(0.26))
	if short_sleeve:
		_rect(img, 6, 19 + b, 2, 3, skin.darkened(0.18))    # bare forearm
	else:
		_rect(img, 6, 21 + b, 2, 1, accent.darkened(0.10))  # cuff
	_disc(img, 7, 23 + b, 1, skin.darkened(0.22))

	# ── Pants / legs ──────────────────────────────────────────────────────────────
	_draw_pants(img, kit["pants"], trim, skin, lf, lb, b)

	# ── Shoes ───────────────────────────────────────────────────────────────────────
	_draw_shoes(img, kit["shoes"], trim, skin, lf, lb, b)

	# ── Top (torso garment) ──────────────────────────────────────────────────────
	_draw_top(img, top, jac, accent, skin, b)

	# ── Neck + slim choker (shared) ──────────────────────────────────────────────
	_rect(img, 11, 11 + b, 3, 1, skin.darkened(0.22))
	if top == 0:
		_rect(img, 10, 12 + b, 5, 1, Color(0.10, 0.10, 0.12))

	# ── Head: face ────────────────────────────────────────────────────────────────
	var skin_l := skin.lightened(0.14)
	var skin_d := skin.darkened(0.22)
	_rect(img, 8, 5 + b, 8, 7, skin)
	_rect(img, 8, 5 + b, 8, 2, skin_l)
	_rect(img, 14, 6 + b, 2, 5, skin_d)
	_px(img, 8, 11 + b, Color(0, 0, 0, 0))
	_px(img, 15, 11 + b, Color(0, 0, 0, 0))

	# ── Hair (style-dependent) ───────────────────────────────────────────────────
	_draw_hair(img, kit["hairstyle"], hair, b)

	# eyes/brow/nose/mouth (the franja covers the right eye; others show both)
	_px(img, 9, 7 + b, hair.darkened(0.34))                 # left brow
	_rect(img, 9, 8 + b, 2, 1, OUTLINE)                     # left eye
	_px(img, 9, 8 + b, Color(0.72, 0.76, 0.82))
	if kit["hairstyle"] != 0:                               # right eye (hidden under the franja)
		_px(img, 13, 7 + b, hair.darkened(0.34))
		_rect(img, 13, 8 + b, 2, 1, OUTLINE)
		_px(img, 13, 8 + b, Color(0.66, 0.70, 0.76))
	_px(img, 11, 9 + b, skin_d)                             # nose
	_px(img, 10, 10 + b, skin_d)                            # mouth

	# ── Front arm (over the top); hand swings with the pose ──────────────────────
	var sh := Vector2i(16, 16 + b)
	var hd := Vector2i(16 + am.x, 22 + b + am.y)
	if short_sleeve:
		_limb(img, sh, Vector2i(16, 18 + b), 1, sleeve)     # short sleeve cap
		_limb(img, Vector2i(16, 18 + b), hd, 1, skin)       # bare forearm
		_rect(img, hd.x - 1, hd.y, 2, 2, skin)
	else:
		_limb(img, sh, hd, 1, sleeve)
		_px(img, sh.x, sh.y, sleeve.lightened(0.16))
		_rect(img, hd.x - 1, hd.y - 1, 2, 2, accent)        # cuff
		_rect(img, hd.x - 1, hd.y + 1, 2, 2, skin)          # hand


# ── Part: hair ────────────────────────────────────────────────────────────────────
static func _draw_hair(img: Image, style: int, hair: Color, b: int) -> void:
	var hl := hair.lightened(0.24)
	var hd := hair.darkened(0.34)
	match style:
		0:   # franja (KOF fringe over the right eye + spike)
			_rect(img, 7, 2 + b, 9, 4, hair)
			_rect(img, 7, 2 + b, 9, 1, hl)
			_px(img, 7, 2 + b, Color(0, 0, 0, 0)); _px(img, 15, 2 + b, Color(0, 0, 0, 0))
			_rect(img, 7, 5 + b, 2, 3, hair)
			_rect(img, 12, 5 + b, 4, 3, hair)
			_rect(img, 13, 8 + b, 3, 2, hair)
			_px(img, 15, 10 + b, hair); _px(img, 15, 11 + b, hd)
			_px(img, 12, 5 + b, hl); _px(img, 14, 4 + b, hl); _px(img, 13, 7 + b, hd)
		1:   # espetado (spiky)
			_rect(img, 7, 4 + b, 9, 3, hair)
			_rect(img, 7, 4 + b, 9, 1, hl)
			for sx: int in [7, 9, 11, 13, 15]:              # upward spikes
				_px(img, sx, 3 + b, hair); _px(img, sx, 2 + b, hd)
			_px(img, 9, 1 + b, hair); _px(img, 13, 1 + b, hair)
			_rect(img, 7, 6 + b, 2, 2, hair)                # sideburn
		2:   # rabo (ponytail tied at the back, tail hanging down behind)
			_rect(img, 7, 2 + b, 9, 4, hair)                # crown
			_rect(img, 7, 2 + b, 9, 1, hl)
			_px(img, 7, 2 + b, Color(0, 0, 0, 0)); _px(img, 15, 2 + b, Color(0, 0, 0, 0))
			_rect(img, 7, 5 + b, 1, 2, hair)                # small left fringe
			_rect(img, 5, 5 + b, 3, 2, hair)                # gathered at the back
			_rect(img, 4, 7 + b, 3, 3, hair)                # upper tail
			_rect(img, 3, 10 + b, 3, 4, hair)               # lower tail (drifts back + down)
			_rect(img, 3, 10 + b, 1, 4, hl)
			_px(img, 4, 14 + b, hd)                         # tip
		3:   # curto (short neat cut)
			_rect(img, 7, 3 + b, 9, 3, hair)
			_rect(img, 7, 3 + b, 9, 1, hl)
			_px(img, 7, 3 + b, Color(0, 0, 0, 0)); _px(img, 15, 3 + b, Color(0, 0, 0, 0))
			_rect(img, 7, 5 + b, 1, 2, hair); _rect(img, 15, 5 + b, 1, 2, hd)
			_px(img, 9, 4 + b, hl)
		4:   # moicano (mohawk: tall centre strip, shaved sides)
			_rect(img, 10, 0 + b, 3, 6, hair)               # centre crest
			_rect(img, 10, 0 + b, 1, 6, hl)
			_px(img, 11, 0 + b, hl)
			_rect(img, 7, 4 + b, 2, 2, hd)                  # shaved/short sides
			_rect(img, 14, 4 + b, 2, 2, hd)
		5:   # longo (long hair falling past the shoulders)
			_rect(img, 7, 2 + b, 9, 5, hair)                # crown + fringe
			_rect(img, 7, 2 + b, 9, 1, hl)
			_px(img, 7, 2 + b, Color(0, 0, 0, 0)); _px(img, 15, 2 + b, Color(0, 0, 0, 0))
			_rect(img, 6, 5 + b, 2, 11, hair)               # left fall
			_rect(img, 16, 5 + b, 2, 11, hd)                # right fall (shaded)
			_px(img, 6, 5 + b, hl)


# ── Part: top / torso garment ──────────────────────────────────────────────────
static func _draw_top(img: Image, style: int, jac: Color, accent: Color, skin: Color, b: int) -> void:
	var jl := jac.lightened(0.16)
	var jd := jac.darkened(0.30)
	var ad := accent.darkened(0.18)
	var skin_d := skin.darkened(0.22)
	match style:
		0:   # bolero — cropped black jacket + popped white collar + tail + gold studs
			_rect(img, 10, 21 + b, 5, 8, accent)            # white coat-tail
			_rect(img, 10, 21 + b, 1, 8, accent.lightened(0.06))
			_rect(img, 14, 21 + b, 1, 8, ad)
			_px(img, 12, 24 + b, ad); _px(img, 12, 27 + b, ad)
			_rect(img, 11, 29 + b, 3, 1, ad); _px(img, 12, 30 + b, ad)
			_rect(img, 8, 15 + b, 9, 6, jac)                # bolero body
			_rect(img, 8, 15 + b, 2, 6, jl)
			_rect(img, 15, 15 + b, 2, 6, jd)
			_px(img, 12, 16 + b, GOLD); _px(img, 12, 18 + b, GOLD); _px(img, 12, 20 + b, GOLD)
			_rect(img, 7, 12 + b, 3, 2, accent)             # collar wings
			_px(img, 6, 12 + b, accent); _px(img, 9, 14 + b, accent)
			_rect(img, 14, 12 + b, 3, 2, ad)
			_px(img, 17, 12 + b, ad); _px(img, 14, 14 + b, ad)
			_rect(img, 11, 13 + b, 3, 3, skin)              # open chest V
			_px(img, 12, 15 + b, skin_d)
		1:   # jaqueta — full zip-up jacket
			_rect(img, 8, 13 + b, 9, 10, jac)
			_rect(img, 8, 13 + b, 2, 10, jl)
			_rect(img, 15, 13 + b, 2, 10, jd)
			_rect(img, 8, 13 + b, 9, 1, jl)                 # collar line
			_rect(img, 12, 13 + b, 1, 10, accent)           # zipper
			_px(img, 12, 21 + b, GOLD)                      # zip pull
		2:   # moletom — hoodie with a hood + pocket + drawstrings
			_rect(img, 8, 13 + b, 9, 10, jac)
			_rect(img, 8, 13 + b, 2, 10, jl)
			_rect(img, 15, 13 + b, 2, 10, jd)
			_rect(img, 7, 11 + b, 11, 3, jd)                # hood bunched at the neck
			_rect(img, 7, 11 + b, 11, 1, jl)
			_rect(img, 10, 18 + b, 5, 3, jd)                # front pocket
			_px(img, 11, 14 + b, accent); _px(img, 13, 14 + b, accent)   # drawstrings
		3:   # colete — vest over a shirt (shirt = accent sleeves)
			_rect(img, 8, 13 + b, 9, 10, accent)            # shirt base
			_rect(img, 8, 13 + b, 9, 1, accent.lightened(0.1))
			_rect(img, 8, 13 + b, 3, 10, jac)               # vest left panel
			_rect(img, 14, 13 + b, 3, 10, jd)               # vest right panel
			_rect(img, 8, 13 + b, 1, 10, jl)
			_px(img, 12, 16 + b, GOLD); _px(img, 12, 19 + b, GOLD)
		4:   # camiseta — simple t-shirt, crew neck
			_rect(img, 8, 13 + b, 9, 10, jac)
			_rect(img, 8, 13 + b, 9, 2, jl)
			_rect(img, 15, 13 + b, 2, 10, jd)
			_rect(img, 11, 13 + b, 3, 2, skin)              # crew-neck skin
			_px(img, 12, 14 + b, skin_d)
		5:   # sobretudo — long coat with split tail + collar
			_rect(img, 9, 21 + b, 7, 10, jac)               # long coat skirt
			_rect(img, 9, 21 + b, 1, 10, jl)
			_rect(img, 15, 21 + b, 1, 10, jd)
			_rect(img, 12, 22 + b, 1, 9, jd)                # centre split
			_rect(img, 8, 13 + b, 9, 9, jac)                # upper coat
			_rect(img, 8, 13 + b, 2, 9, jl)
			_rect(img, 15, 13 + b, 2, 9, jd)
			_rect(img, 7, 12 + b, 4, 2, accent)             # lapel left
			_rect(img, 13, 12 + b, 4, 2, ad)                # lapel right
			_rect(img, 12, 15 + b, 1, 7, accent)            # inner placket


# ── Part: pants / legs ───────────────────────────────────────────────────────────
static func _draw_pants(img: Image, style: int, trim: Color, skin: Color, lf: Vector2i, lb: Vector2i, b: int) -> void:
	var tl := trim.lightened(0.22)
	var td := trim.darkened(0.28)
	var skin_d := skin.darkened(0.22)
	match style:
		0:   # justa (slim, tucked)
			_rect(img, 9 + lb.x, 23 + lb.y + b, 2, 6, td)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 3, 6, trim)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 1, 6, tl)
		1:   # larga (baggy / flared)
			_rect(img, 8 + lb.x, 23 + lb.y + b, 4, 6, td)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 5, 6, trim)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 1, 6, tl)
			_rect(img, 8 + lb.x, 28 + lb.y + b, 4, 1, td)   # flared hem
		2:   # bermuda (shorts + bare shins)
			_rect(img, 9 + lb.x, 23 + lb.y + b, 2, 3, td)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 3, 3, trim)
			_rect(img, 13 + lf.x, 23 + lf.y + b, 1, 3, tl)
			_rect(img, 9 + lb.x, 26 + lb.y + b, 2, 3, skin_d)   # back shin
			_rect(img, 14 + lf.x, 26 + lf.y + b, 2, 3, skin)    # front shin
		3:   # saia (long robe/skirt panel)
			_rect(img, 9 + lb.x, 26 + lb.y + b, 2, 3, skin_d)   # shins peek out
			_rect(img, 14 + lf.x, 26 + lf.y + b, 2, 3, skin)
			for r in range(6):                                   # widening skirt
				var w := 5 + r
				_rect(img, 12 - w / 2, 22 + r + b, w, 1, trim if r % 2 == 0 else td)
			_rect(img, 9, 22 + b, 1, 6, tl)


# ── Part: shoes ────────────────────────────────────────────────────────────────────
static func _draw_shoes(img: Image, style: int, trim: Color, skin: Color, lf: Vector2i, lb: Vector2i, b: int) -> void:
	var tl := trim.lightened(0.22)
	var td := trim.darkened(0.28)
	match style:
		0:   # botas (flared boots, trim-coloured)
			_rect(img, 8 + lb.x, 28 + lb.y + b, 4, 4, td)
			_rect(img, 8 + lb.x, 28 + lb.y + b, 4, 1, td.lightened(0.22))
			_rect(img, 8 + lb.x, 31 + lb.y + b, 4, 1, SOLE)
			_rect(img, 13 + lf.x, 28 + lf.y + b, 5, 4, trim)
			_rect(img, 13 + lf.x, 28 + lf.y + b, 5, 1, tl)
			_rect(img, 13 + lf.x, 31 + lf.y + b, 5, 1, SOLE)
		1:   # tenis (sneakers: coloured upper + white sole)
			_rect(img, 8 + lb.x, 29 + lb.y + b, 4, 2, td)
			_rect(img, 8 + lb.x, 31 + lb.y + b, 4, 1, WHITE)
			_rect(img, 13 + lf.x, 29 + lf.y + b, 5, 2, trim)
			_rect(img, 13 + lf.x, 31 + lf.y + b, 5, 1, WHITE)
			_px(img, 14 + lf.x, 29 + lf.y + b, WHITE)       # lace
		2:   # sapato (low dark dress shoe)
			_rect(img, 8 + lb.x, 30 + lb.y + b, 4, 2, Color(0.12, 0.10, 0.09))
			_rect(img, 13 + lf.x, 30 + lf.y + b, 5, 2, Color(0.16, 0.13, 0.11))
			_rect(img, 13 + lf.x, 30 + lf.y + b, 5, 1, Color(0.30, 0.24, 0.18))
		3:   # sandalia (bare foot + straps)
			_rect(img, 8 + lb.x, 30 + lb.y + b, 4, 2, skin.darkened(0.18))
			_rect(img, 13 + lf.x, 30 + lf.y + b, 5, 2, skin)
			_px(img, 14 + lf.x, 30 + lf.y + b, Color(0.30, 0.20, 0.12))   # straps
			_px(img, 16 + lf.x, 30 + lf.y + b, Color(0.30, 0.20, 0.12))
			_rect(img, 13 + lf.x, 31 + lf.y + b, 5, 1, SOLE)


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
