## HeroPicks.gd
## Hand-authored 24x34 pixel-art hero designs offered as CHOICES for the player's
## look. Each `_opt_*` draws a distinct idle silhouette (sci-fi-survivor flavoured,
## plus broader variety) — crisp limited-palette pixel art with a top-left light and
## a dark contour, NOT the muddy posterised-photo look of the asset composer.
## render(name) -> Image (idle only, for the picker gallery). Once the player picks a
## look it gets promoted to a full pose set + wired into the customizer.
class_name HeroPicks

const W := 24
const H := 34

const OUTLINE := Color(0.05, 0.07, 0.10)
const GLOVE   := Color(0.16, 0.18, 0.22)


static func names() -> Array:
	return ["piloto", "sobrevivente", "engenheira", "batedor", "blindado", "explorador"]


static func labels() -> Dictionary:
	return {
		"piloto": "Piloto",
		"sobrevivente": "Sobrevivente",
		"engenheira": "Engenheira",
		"batedor": "Batedor",
		"blindado": "Blindado Leve",
		"explorador": "Explorador",
	}


static func render(name: String) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	match name:
		"piloto": _opt_piloto(img)
		"sobrevivente": _opt_sobrevivente(img)
		"engenheira": _opt_engenheira(img)
		"batedor": _opt_batedor(img)
		"blindado": _opt_blindado(img)
		"explorador": _opt_explorador(img)
		_: _opt_piloto(img)
	_outline(img)
	return img


static func texture(name: String) -> Texture2D:
	return ImageTexture.create_from_image(render(name))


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


## Shared straight-stance legs + boots (back leg shaded, front leg lit).
static func _legs(img: Image, pants: Color, pants_d: Color, boot: Color) -> void:
	_rect(img, 8, 24, 3, 5, pants_d)                 # back shin
	_rect(img, 8, 29, 4, 3, boot.darkened(0.16))     # back boot
	_rect(img, 12, 24, 3, 5, pants)                  # front shin
	_rect(img, 12, 24, 1, 5, pants.lightened(0.22))  # lit edge
	_rect(img, 12, 29, 4, 3, boot)                   # front boot
	_rect(img, 12, 29, 4, 1, boot.lightened(0.26))   # boot toe highlight


## Hanging front arm + hand.
static func _front_arm(img: Image, sleeve: Color, hand_col: Color) -> void:
	_limb(img, Vector2i(14, 15), Vector2i(16, 21), 1, sleeve)
	_px(img, 14, 15, sleeve.lightened(0.22))
	_disc(img, 16, 21, 1, hand_col)


## A human face block with two eyes + cheek/jaw shading. `top` is the first face row.
static func _face(img: Image, top: int, skin: Color) -> void:
	var skin_l := skin.lightened(0.16)
	var skin_d := skin.darkened(0.24)
	_rect(img, 7, top, 9, 13 - top, skin)
	_rect(img, 7, top, 9, 2, skin_l)                 # forehead light
	_rect(img, 14, top + 1, 2, 12 - top, skin_d)     # shaded cheek
	_px(img, 11, top + 3, OUTLINE)                   # eyes (toward front)
	_px(img, 14, top + 3, OUTLINE)
	_px(img, 11, top + 2, skin_l)                    # brow highlight
	_rect(img, 9, 12, 5, 1, skin_d)                  # jaw shade


# ── Option 1: Piloto — sci-fi flight suit, human face, glowing chest light ────────
static func _opt_piloto(img: Image) -> void:
	var suit := Color(0.26, 0.55, 0.60)              # brighter teal so the body reads
	var suit_d := suit.darkened(0.30)
	var suit_l := suit.lightened(0.26)
	var skin := Color(0.80, 0.62, 0.45)
	var hair := Color(0.30, 0.20, 0.11)
	var boot := Color(0.13, 0.17, 0.22)
	var accent := Color(0.45, 1.7, 2.0)              # HDR cyan -> blooms
	_legs(img, suit, suit_d, boot)
	_rect(img, 7, 14, 9, 10, suit)                   # torso
	_rect(img, 7, 14, 2, 10, suit_l)
	_rect(img, 14, 14, 2, 10, suit_d)
	_rect(img, 7, 22, 9, 2, suit_d)                  # belt
	_rect(img, 11, 14, 1, 8, suit_l)                 # central zipper
	_disc(img, 12, 17, 1, accent)                    # chest light
	_px(img, 12, 17, Color(1.9, 2.4, 2.6))
	_rect(img, 7, 13, 9, 2, suit_d)                  # collar
	_rect(img, 8, 12, 7, 1, suit_l)                  # raised collar lip
	_front_arm(img, suit, GLOVE)
	_rect(img, 6, 3, 11, 3, hair)                    # hair cap
	_rect(img, 6, 3, 11, 1, hair.lightened(0.22))
	_px(img, 15, 5, hair)                            # side fringe
	_px(img, 15, 6, hair)
	_face(img, 5, skin)
	_px(img, 6, 3, Color(0, 0, 0, 0))                # round corners
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Option 2: Sobrevivente — hood DOWN, face + scarf, salvage pack ────────────────
static func _opt_sobrevivente(img: Image) -> void:
	var suit := Color(0.42, 0.47, 0.38)              # brighter drab field-green
	var suit_d := suit.darkened(0.30)
	var suit_l := suit.lightened(0.24)
	var hood := Color(0.30, 0.37, 0.40)
	var scarf := Color(0.82, 0.42, 0.18)
	var scarf_l := scarf.lightened(0.22)
	var skin := Color(0.78, 0.60, 0.44)
	var hair := Color(0.32, 0.20, 0.11)
	var boot := Color(0.16, 0.18, 0.16)
	var pack := Color(0.34, 0.40, 0.38)
	_rect(img, 3, 15, 4, 8, pack.darkened(0.30))     # backpack
	_rect(img, 4, 16, 3, 6, pack)
	_rect(img, 4, 18, 3, 1, pack.darkened(0.30))
	_legs(img, suit, suit_d, boot)
	_rect(img, 6, 12, 11, 3, hood)                   # hood bunched on shoulders
	_rect(img, 6, 12, 2, 3, hood.lightened(0.22))
	_rect(img, 7, 14, 9, 10, suit)                   # torso
	_rect(img, 7, 14, 2, 10, suit_l)
	_rect(img, 14, 14, 2, 10, suit_d)
	_rect(img, 7, 22, 9, 2, suit_d)                  # belt
	_front_arm(img, suit, GLOVE)
	_rect(img, 7, 12, 8, 2, scarf)                   # scarf over collar
	_rect(img, 7, 12, 8, 1, scarf_l)
	_px(img, 6, 14, scarf)                           # scarf ends
	_px(img, 5, 15, scarf)
	_px(img, 15, 13, scarf)
	_rect(img, 6, 3, 11, 3, hair)                    # hair (hood is down)
	_rect(img, 6, 3, 11, 1, hair.lightened(0.20))
	_face(img, 5, skin)
	_px(img, 6, 3, Color(0, 0, 0, 0))
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Option 3: Engenheira — ponytail, forehead goggles, utility vest ───────────────
static func _opt_engenheira(img: Image) -> void:
	var shirt := Color(0.55, 0.28, 0.20)
	var vest := Color(0.24, 0.31, 0.37)
	var vest_d := vest.darkened(0.32)
	var vest_l := vest.lightened(0.26)
	var pants := Color(0.27, 0.27, 0.30)
	var skin := Color(0.83, 0.64, 0.48)
	var hair := Color(0.40, 0.24, 0.10)
	var hair_l := hair.lightened(0.22)
	var boot := Color(0.13, 0.11, 0.10)
	var lens := Color(1.0, 0.78, 0.25)
	_rect(img, 4, 5, 3, 9, hair)                     # ponytail hanging back
	_rect(img, 4, 5, 2, 9, hair_l)
	_px(img, 5, 14, hair)
	_legs(img, pants, pants.darkened(0.30), boot)
	_rect(img, 8, 14, 8, 10, shirt)                  # shirt (slimmer torso)
	_rect(img, 8, 14, 2, 10, shirt.lightened(0.20))
	_rect(img, 8, 14, 3, 9, vest)                    # vest left panel
	_rect(img, 13, 14, 3, 9, vest_d)                 # vest right panel
	_rect(img, 8, 14, 1, 9, vest_l)
	_rect(img, 8, 22, 8, 2, Color(0.18, 0.15, 0.13)) # tool belt
	_px(img, 11, 22, lens)                           # belt buckle/light
	_front_arm(img, shirt, skin)
	_rect(img, 6, 3, 11, 2, hair)                    # hair top (only 2 rows)
	_rect(img, 6, 3, 11, 1, hair_l)
	_face(img, 6, skin)
	_rect(img, 7, 5, 9, 2, Color(0.13, 0.13, 0.15))  # goggle band across the brow
	_rect(img, 8, 5, 3, 2, lens)                     # left lens
	_rect(img, 12, 5, 3, 2, lens)                    # right lens
	_px(img, 8, 5, lens.lightened(0.45))             # lens glints
	_px(img, 12, 5, lens.lightened(0.45))
	_px(img, 6, 3, Color(0, 0, 0, 0))
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Option 4: Batedor — cap, open jacket over a shirt, X chest straps ─────────────
static func _opt_batedor(img: Image) -> void:
	var jacket := Color(0.32, 0.46, 0.30)            # brighter field-jacket green
	var jacket_d := jacket.darkened(0.30)
	var jacket_l := jacket.lightened(0.24)
	var shirt := Color(0.80, 0.72, 0.52)
	var pants := Color(0.34, 0.38, 0.27)
	var strap := Color(0.20, 0.15, 0.10)
	var skin := Color(0.81, 0.62, 0.46)
	var hair := Color(0.28, 0.18, 0.10)
	var cap := Color(0.21, 0.30, 0.21)
	var boot := Color(0.16, 0.15, 0.12)
	_legs(img, pants, pants.darkened(0.28), boot)
	_rect(img, 7, 14, 9, 10, jacket)                 # field jacket
	_rect(img, 7, 14, 2, 10, jacket_l)               # lit left
	_rect(img, 14, 14, 2, 10, jacket_d)              # shaded right
	_rect(img, 11, 14, 1, 9, jacket_l)               # centre zip
	_limb(img, Vector2i(8, 14), Vector2i(15, 22), 0, strap)    # diagonal bandolier
	_rect(img, 7, 22, 9, 2, strap)                   # belt
	_rect(img, 9, 22, 2, 2, shirt)                   # tan belt pouch
	_front_arm(img, jacket, skin)
	_rect(img, 6, 3, 11, 4, cap)                     # cap pulled down
	_rect(img, 6, 3, 11, 1, cap.lightened(0.26))
	_rect(img, 6, 6, 11, 1, cap.darkened(0.22))      # cap brim shadow
	_px(img, 6, 6, hair)                             # hair tufts under cap
	_px(img, 16, 6, hair)
	_face(img, 7, skin)
	_px(img, 6, 3, Color(0, 0, 0, 0))
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Option 5: Blindado Leve — open-face helmet (human face) + crest + pauldron ────
static func _opt_blindado(img: Image) -> void:
	var armor := Color(0.62, 0.67, 0.73)
	var armor_d := armor.darkened(0.34)
	var armor_l := armor.lightened(0.26)
	var under := Color(0.24, 0.26, 0.31)
	var crest := Color(0.85, 0.28, 0.26)
	var skin := Color(0.80, 0.61, 0.45)
	var boot := Color(0.12, 0.13, 0.16)
	_legs(img, under, under.darkened(0.28), boot)
	_rect(img, 8, 24, 3, 4, armor)                   # greave plates over front shin
	_rect(img, 8, 24, 1, 4, armor_l)
	_rect(img, 12, 24, 3, 4, armor)
	_rect(img, 12, 24, 1, 4, armor_l)
	_rect(img, 7, 14, 9, 9, armor)                   # chestplate
	_rect(img, 7, 14, 2, 9, armor_l)
	_rect(img, 14, 14, 2, 9, armor_d)
	_rect(img, 7, 14, 9, 1, armor_l)                 # collar highlight
	_rect(img, 7, 21, 9, 2, armor_d)                 # lower lip / belt
	_rect(img, 13, 15, 3, 3, armor_d)                # right pauldron
	_px(img, 11, 18, armor_l)                        # centre rivet
	_front_arm(img, armor, GLOVE)
	_rect(img, 6, 3, 11, 5, armor)                   # helmet crown
	_rect(img, 6, 3, 11, 1, armor_l)
	_rect(img, 6, 3, 2, 5, armor_l)
	_rect(img, 15, 3, 2, 5, armor_d)
	_rect(img, 10, 1, 3, 3, crest)                   # crest fin
	_rect(img, 10, 1, 1, 3, crest.lightened(0.24))
	_rect(img, 7, 8, 9, 5, skin)                     # face band (open visor)
	_rect(img, 14, 8, 2, 5, skin.darkened(0.24))
	_px(img, 11, 9, OUTLINE)                         # eyes
	_px(img, 14, 9, OUTLINE)
	_rect(img, 6, 8, 2, 4, armor)                    # left cheek guard
	_rect(img, 15, 8, 2, 4, armor_d)                 # right cheek guard
	_px(img, 6, 3, Color(0, 0, 0, 0))
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Option 6: Explorador — classic tunic + belt, hair, satchel ────────────────────
static func _opt_explorador(img: Image) -> void:
	var tunic := Color(0.24, 0.43, 0.64)
	var tunic_d := tunic.darkened(0.32)
	var tunic_l := tunic.lightened(0.26)
	var pants := Color(0.35, 0.28, 0.17)
	var belt := Color(0.22, 0.16, 0.09)
	var skin := Color(0.82, 0.63, 0.47)
	var hair := Color(0.42, 0.28, 0.12)
	var boot := Color(0.20, 0.14, 0.08)
	var satchel := Color(0.40, 0.28, 0.16)
	_rect(img, 3, 18, 4, 5, satchel.darkened(0.28))  # satchel at hip
	_rect(img, 4, 18, 3, 4, satchel)
	_legs(img, pants, pants.darkened(0.28), boot)
	_rect(img, 7, 14, 9, 8, tunic)                   # tunic body
	_rect(img, 7, 14, 2, 8, tunic_l)
	_rect(img, 14, 14, 2, 8, tunic_d)
	_rect(img, 6, 20, 11, 3, tunic)                  # tunic skirt flare
	_rect(img, 6, 22, 11, 1, tunic_d)
	_rect(img, 7, 19, 9, 1, belt)                    # belt
	_px(img, 11, 19, Color(0.85, 0.70, 0.30))        # buckle
	_rect(img, 7, 13, 9, 2, tunic_d)                 # collar
	_front_arm(img, tunic, skin)
	_rect(img, 6, 3, 11, 3, hair)                    # hair
	_rect(img, 6, 3, 11, 1, hair.lightened(0.22))
	_px(img, 15, 5, hair)
	_px(img, 16, 6, hair)
	_face(img, 5, skin)
	_px(img, 6, 3, Color(0, 0, 0, 0))
	_px(img, 16, 3, Color(0, 0, 0, 0))


# ── Outline: dark 1px contour + faint lit upper-left rim ──────────────────────────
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
