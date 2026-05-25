## HeroHD.gd
## A higher-fidelity protagonist sprite drawn in its OWN art register so the hero
## reads as distinct from the flat chibi townsfolk (HeroSprite). Bigger canvas
## (32x48 vs the NPC 24x34) with a detailed human face (brow/eyes/nose/mouth/ear +
## hair strands), 4-tone material shading, an upper-left rim light, ambient
## occlusion in the crevices and a SELECTIVE coloured outline (darkened fill, not
## flat black). render(kit) returns an idle Image; kit chooses hair/skin/outfit so
## several flavours of the same refined style can be offered as picks.
class_name HeroHD

const W := 32
const H := 48

const DARK := Color(0.04, 0.05, 0.08)


static func kits() -> Array:
	# Three flavours of the same refined sci-fi-survivor register.
	return [
		{
			"id": "azul", "label": "Aventureiro Azul",
			"skin": Color(0.82, 0.63, 0.47), "hair": Color(0.34, 0.22, 0.12), "hairstyle": "swept",
			"jacket": Color(0.20, 0.40, 0.62), "pants": Color(0.24, 0.26, 0.32),
			"scarf": Color(0.86, 0.52, 0.22), "accent": Color(0.5, 1.7, 2.1),
		},
		{
			"id": "verde", "label": "Batedora",
			"skin": Color(0.80, 0.60, 0.44), "hair": Color(0.16, 0.12, 0.09), "hairstyle": "ponytail",
			"jacket": Color(0.24, 0.42, 0.30), "pants": Color(0.22, 0.22, 0.20),
			"scarf": Color(0, 0, 0, 0), "accent": Color(1.6, 1.3, 0.4),
		},
		{
			"id": "grafite", "label": "Piloto Sombrio",
			"skin": Color(0.78, 0.58, 0.42), "hair": Color(0.55, 0.42, 0.22), "hairstyle": "short",
			"jacket": Color(0.26, 0.28, 0.34), "pants": Color(0.17, 0.18, 0.22),
			"scarf": Color(0, 0, 0, 0), "accent": Color(0.6, 1.9, 2.2),
		},
	]


static func render(kit: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_draw(img, kit)
	_rim_and_outline(img)
	return img


static func texture(kit: Dictionary) -> Texture2D:
	return ImageTexture.create_from_image(render(kit))


# ── Raster helpers ──────────────────────────────────────────────────────────────

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		if c.a >= 1.0:
			img.set_pixel(x, y, c)
		elif c.a > 0.0:
			var b := img.get_pixel(x, y)
			img.set_pixel(x, y, b.lerp(c, c.a) if b.a > 0.0 else Color(c.r, c.g, c.b, 1.0))

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(h):
		for i in range(w):
			_px(img, x + i, y + j, c)

static func _hline(img: Image, x0: int, x1: int, y: int, c: Color) -> void:
	for x in range(x0, x1 + 1):
		_px(img, x, y, c)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				_px(img, x, y, c)


# ── Render ──────────────────────────────────────────────────────────────────────

static func _draw(img: Image, kit: Dictionary) -> void:
	var skin: Color = kit["skin"]
	var skin_l := skin.lightened(0.16)
	var skin_d := skin.darkened(0.20)
	var skin_dd := skin.darkened(0.40)
	var hair: Color = kit["hair"]
	var hair_l := hair.lightened(0.26)
	var hair_d := hair.darkened(0.30)
	var jac: Color = kit["jacket"]
	var jac_l := jac.lightened(0.26)
	var jac_d := jac.darkened(0.28)
	var jac_dd := jac.darkened(0.48)
	var pants: Color = kit["pants"]
	var pants_l := pants.lightened(0.22)
	var pants_d := pants.darkened(0.30)
	var boot := Color(0.13, 0.13, 0.16)
	var boot_l := boot.lightened(0.30)
	var accent: Color = kit["accent"]
	var scarf: Color = kit["scarf"]
	var style: String = kit.get("hairstyle", "short")

	# ── Legs (slightly apart) + boots ───────────────────────────────────────────
	# back leg (shaded)
	_rect(img, 12, 34, 4, 9, pants_d)
	_rect(img, 12, 43, 5, 4, boot.darkened(0.18))
	_rect(img, 12, 43, 5, 1, boot.darkened(0.05))
	# front leg
	_rect(img, 17, 34, 4, 9, pants)
	_rect(img, 17, 34, 1, 9, pants_l)              # lit seam
	_rect(img, 20, 34, 1, 9, pants_d)              # shaded seam
	_px(img, 18, 38, pants_d)                      # knee crease
	_px(img, 19, 38, pants_d)
	# front boot
	_rect(img, 16, 43, 6, 4, boot)
	_rect(img, 16, 43, 6, 1, boot_l)               # cuff highlight
	_rect(img, 16, 46, 6, 1, DARK)                 # sole
	_px(img, 17, 44, boot_l)                       # lace glint

	# ── Torso: a fitted survivor jacket ───────────────────────────────────────────
	_rect(img, 10, 19, 12, 14, jac)                # jacket body
	_rect(img, 10, 19, 3, 14, jac_l)               # lit left side
	_rect(img, 19, 19, 3, 14, jac_d)               # shaded right side
	_rect(img, 10, 19, 12, 1, jac_l)               # top seam highlight
	# collar (raised) with a V opening showing a dark undershirt
	_rect(img, 11, 17, 10, 3, jac_d)
	_rect(img, 11, 17, 10, 1, jac_l)
	_rect(img, 14, 18, 4, 3, jac_dd)               # V neck shadow
	_rect(img, 15, 18, 2, 2, skin_d)               # collarbone skin in the V
	# central zipper + pull
	_rect(img, 15, 20, 1, 12, jac_l)
	_px(img, 15, 31, accent)                       # zip pull catches the chest glow
	# chest pocket (left) + seam
	_rect(img, 11, 24, 4, 4, jac)
	_rect(img, 11, 24, 4, 1, jac_l)
	_rect(img, 11, 27, 4, 1, jac_dd)
	# glowing Aetherium pip on the right chest (HDR -> blooms; NPCs have nothing like it)
	_disc(img, 18, 24, 1, accent)
	_px(img, 18, 24, Color(2.0, 2.4, 2.6))
	# belt + buckle
	_rect(img, 10, 31, 12, 2, Color(0.16, 0.14, 0.12))
	_rect(img, 15, 31, 2, 2, Color(0.72, 0.62, 0.30))
	# AO where the arm/shoulders meet the torso
	_rect(img, 19, 20, 1, 6, jac_dd)
	_rect(img, 10, 20, 1, 4, jac_dd)

	# ── Back arm (behind, shaded) ─────────────────────────────────────────────────
	_rect(img, 8, 20, 3, 10, jac_d)
	_rect(img, 8, 29, 3, 2, skin_d)                # back hand

	# scarf (optional) over the collar, trailing on the shaded side
	if scarf.a > 0.0:
		var scarf_l := scarf.lightened(0.22)
		_rect(img, 11, 16, 10, 2, scarf)
		_rect(img, 11, 16, 10, 1, scarf_l)
		_rect(img, 20, 17, 2, 5, scarf)            # trailing tail
		_px(img, 21, 22, scarf.darkened(0.2))

	# ── Front arm (over torso) + glove ────────────────────────────────────────────
	_rect(img, 21, 20, 3, 10, jac)
	_rect(img, 21, 20, 1, 10, jac_l)               # lit edge
	_rect(img, 21, 28, 3, 1, jac_dd)               # cuff shade
	_rect(img, 21, 29, 3, 3, Color(0.15, 0.16, 0.20))   # glove
	_px(img, 21, 29, Color(0.28, 0.30, 0.34))

	# ── Head ──────────────────────────────────────────────────────────────────────
	# ponytail sits behind the head
	if style == "ponytail":
		_rect(img, 7, 8, 4, 11, hair)
		_rect(img, 7, 8, 2, 11, hair_l)
		_px(img, 8, 19, hair_d)
	# skull/face base — kept mostly LIT; minimal dark so it never reads as a muddy
	# beard/grime cluster (the failure mode at this size).
	_rect(img, 10, 6, 12, 11, skin)                # face (rows 6..16)
	_rect(img, 10, 6, 12, 2, skin_l)               # forehead light
	_rect(img, 20, 8, 2, 6, skin_d)                # thin shaded right cheek
	# round the chin so the jaw isn't a hard square
	_px(img, 10, 16, Color(0, 0, 0, 0))
	_px(img, 21, 16, Color(0, 0, 0, 0))
	_px(img, 11, 16, skin_d)                       # soft jaw underside
	_px(img, 20, 16, skin_d)
	# ear on the shaded side
	_rect(img, 21, 11, 2, 3, skin_d)
	_px(img, 22, 12, skin_dd)
	# hair: crown + fringe + sideburn + a couple of lit strands
	_rect(img, 9, 3, 14, 5, hair)                  # crown
	_rect(img, 9, 3, 14, 1, hair_l)
	_px(img, 9, 3, Color(0, 0, 0, 0))              # round the crown corners
	_px(img, 22, 3, Color(0, 0, 0, 0))
	_px(img, 10, 3, hair_l)
	_px(img, 21, 3, hair)
	_rect(img, 9, 6, 2, 5, hair)                   # left sideburn
	if style == "swept":
		_hline(img, 11, 19, 7, hair)               # fringe swept across the brow
		_rect(img, 19, 6, 3, 3, hair)
		_px(img, 20, 6, hair_l)
	elif style == "short":
		_hline(img, 11, 20, 7, hair)
		_rect(img, 20, 6, 2, 3, hair)
	else: # ponytail -> small fringe, hair tied back (volume added behind earlier)
		_hline(img, 11, 15, 7, hair)
		_rect(img, 9, 6, 2, 8, hair)               # longer side fall
	_px(img, 12, 4, hair_l)
	_px(img, 16, 3, hair_l)
	# eyebrows: one subtle pixel each
	_px(img, 12, 9, hair_d)
	_px(img, 17, 9, hair_d)
	# eyes: small + clean — a dark eye with a single catchlight (NOT a white block)
	_rect(img, 12, 11, 2, 1, DARK)                 # left eye
	_px(img, 12, 11, Color(0.62, 0.68, 0.74))      # catchlight
	_rect(img, 16, 11, 2, 1, DARK)                 # right eye
	_px(img, 16, 11, Color(0.58, 0.64, 0.70))      # catchlight
	# nose: a single shadow pixel
	_px(img, 16, 13, skin_d)
	# mouth: a short subtle line (skin shade, not dark/lips)
	_px(img, 14, 15, skin_d)
	_px(img, 15, 15, skin_d)


# ── Rim light (upper-left) + selective coloured outline ───────────────────────────
static func _rim_and_outline(img: Image) -> void:
	var dst := img.duplicate()
	for y in range(H):
		for x in range(W):
			if img.get_pixel(x, y).a >= 0.5:
				continue
			var touch := false
			var lit := false
			var lit_col := Color(1, 1, 1, 1)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < W and ny < H and img.get_pixel(nx, ny).a >= 0.5:
					touch = true
					if d.x < 0 or d.y < 0:
						lit = true
						lit_col = img.get_pixel(nx, ny)
			if touch:
				if lit:
					# coloured rim: a brightened tint of the fill it borders (not flat white)
					dst.set_pixel(x, y, lit_col.lightened(0.45))
				else:
					dst.set_pixel(x, y, DARK)
	img.copy_from(dst)
