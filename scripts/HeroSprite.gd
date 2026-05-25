## HeroSprite.gd
## Purpose-built pixel-art humanoids for "O Eco de Core-9", sharing ONE cohesive
## body so the whole cast (the protagonist + the townsfolk) reads as the same
## world. compose(kit) returns frames ({ idle, walk1, walk2, jump, mine1, mine2,
## h }) — same shape the old CharacterComposer returned, so Player/NPC just swap
## the source. A `kit` Dictionary customises colours + head:
##   • the hero  → hooded, glowing cyan VISOR, salvage backpack (the default kit);
##   • townsfolk → a bare FACE (so they read as people), role-coloured suit/scarf,
##     no pack. Faces RIGHT; the caller flips for left.
class_name HeroSprite

const W := 24
const H := 34

# ── Default palette (the protagonist: a hooded scrap scavenger) ────────────────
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
const VISOR    := Color(0.45, 1.5, 1.8)
const VISOR_HI := Color(0.95, 2.1, 2.4)
const CHEST    := Color(0.45, 1.7, 2.0)

const POSES := {
	"idle":  { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(0, 0),  "bob": 0 },
	"walk1": { "legf": Vector2i(2, 0),  "legb": Vector2i(-2, 0), "arm": Vector2i(1, 1),  "bob": -1 },
	"walk2": { "legf": Vector2i(-2, 0), "legb": Vector2i(2, 0),  "arm": Vector2i(-1, 0), "bob": -1 },
	"jump":  { "legf": Vector2i(2, -2), "legb": Vector2i(-2, -1),"arm": Vector2i(1, -5), "bob": -2 },
	"mine1": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(2, -7), "bob": 0 },
	"mine2": { "legf": Vector2i(0, 0),  "legb": Vector2i(0, 0),  "arm": Vector2i(4, 4),  "bob": 1 },
}


static func compose(kit := {}) -> Dictionary:
	var k := _resolve_kit(kit)
	var out := { "h": H }
	for pose_name in POSES:
		out[pose_name] = ImageTexture.create_from_image(_render(POSES[pose_name], k))
	return out


## Fills a kit with defaults. Pass just a few keys (e.g. suit/scarf/face) and the
## shades derive automatically.
static func _resolve_kit(o: Dictionary) -> Dictionary:
	var suit: Color = o.get("suit", SUIT)
	var scarf: Color = o.get("scarf", SCARF)
	var skin: Color = o.get("skin", Color(0.80, 0.60, 0.46))
	var hair: Color = o.get("hair", Color(0.28, 0.18, 0.11))
	var visor: Color = o.get("visor", VISOR)
	return {
		"suit":   suit,
		"suit_d": o.get("suit_d", suit.darkened(0.34)),
		"suit_l": o.get("suit_l", suit.lightened(0.26)),
		"scarf":  scarf,
		"scarf_l": scarf.lightened(0.20),
		"accent": o.get("accent", CHEST),
		"face":   o.get("face", false),
		"pack":   o.get("pack", true),
		"skin":   skin,
		"skin_l": skin.lightened(0.16),
		"skin_d": skin.darkened(0.22),
		"hair":   hair,
		"hair_l": hair.lightened(0.20),
		"visor":  visor,
		"visor_hi": Color(visor.r * 1.5, visor.g * 1.5, visor.b * 1.5),
		# Hostile glowing eyes for corrupted humanoids (alpha 0 = normal dark eyes).
		"eye_glow": o.get("eye_glow", Color(0, 0, 0, 0)),
		# Worn armour plating, coloured by set (alpha 0 = that piece isn't worn, so the
		# base hooded body shows through). The Player builds these from Equipment so
		# equipping a helmet/chest/legs piece visibly armours the matching body region.
		"helmet":      o.get("helmet", Color(0, 0, 0, 0)),
		"chest_armor": o.get("chest_armor", Color(0, 0, 0, 0)),
		"legs_armor":  o.get("legs_armor", Color(0, 0, 0, 0)),
	}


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


# ── Render ─────────────────────────────────────────────────────────────────────

static func _leg(img: Image, base_x: int, dy: int, pants: Color) -> void:
	_rect(img, base_x, 24 + dy, 3, 5, pants)        # shin
	_rect(img, base_x, 29 + dy, 4, 3, BOOT)         # boot (toe points right)


## Plates a greave over a shin drawn by _leg (matching its base_x/dy), leaving the
## boot exposed. Shaded top-left-lit like the rest of the body.
static func _greave(img: Image, base_x: int, dy: int, armor: Color) -> void:
	_rect(img, base_x, 24 + dy, 3, 5, armor)            # shin plate
	_rect(img, base_x, 24 + dy, 1, 5, armor.lightened(0.28))   # lit edge
	_rect(img, base_x, 24 + dy, 3, 1, armor.lightened(0.28))   # knee highlight
	_px(img, base_x + 2, 27 + dy, armor.darkened(0.34))        # shaded inner


static func _render(p: Dictionary, k: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var bob: int = p["bob"]
	var lf: Vector2i = p["legf"]
	var lb: Vector2i = p["legb"]
	var arm: Vector2i = p["arm"]
	var suit: Color = k["suit"]
	var suit_d: Color = k["suit_d"]
	var suit_l: Color = k["suit_l"]

	# Salvage backpack (behind the body) — hero only.
	if k["pack"]:
		_rect(img, 3, 14 + bob, 4, 9, PACK_D)
		_rect(img, 4, 15 + bob, 3, 7, PACK)
		_rect(img, 4, 17 + bob, 3, 1, PACK_D)
		_px(img, 5, 13 + bob, k["scarf"])

	# Legs (back first).
	_leg(img, 8 + lb.x, lb.y + bob, suit_d)
	_leg(img, 12 + lf.x, lf.y + bob, suit)

	# Greaves: armoured plating over both shins when leg armour is worn.
	var legs_armor: Color = k["legs_armor"]
	if legs_armor.a > 0.0:
		_greave(img, 8 + lb.x, lb.y + bob, legs_armor)
		_greave(img, 12 + lf.x, lf.y + bob, legs_armor)

	# Torso (jumpsuit) with top-left light.
	_rect(img, 7, 14 + bob, 9, 10, suit)
	_rect(img, 7, 14 + bob, 2, 10, suit_l)
	_rect(img, 14, 14 + bob, 2, 10, suit_d)
	_rect(img, 7, 22 + bob, 9, 2, suit_d)
	_limb(img, Vector2i(8, 15 + bob), Vector2i(15, 20 + bob), 0, suit_d)   # chest strap
	_disc(img, 13, 17 + bob, 1, k["accent"])                              # chest light/badge

	# Breastplate: layered chest plating + shoulder pauldron over the torso.
	var chest_armor: Color = k["chest_armor"]
	if chest_armor.a > 0.0:
		var ch_d := chest_armor.darkened(0.34)
		var ch_l := chest_armor.lightened(0.28)
		_rect(img, 7, 14 + bob, 9, 8, chest_armor)        # plate face
		_rect(img, 7, 14 + bob, 2, 8, ch_l)               # lit left edge
		_rect(img, 14, 14 + bob, 2, 8, ch_d)              # shaded right edge
		_rect(img, 7, 20 + bob, 9, 2, ch_d)               # lower lip / belt line
		_rect(img, 7, 14 + bob, 9, 1, ch_l)               # collar highlight
		_rect(img, 13, 15 + bob, 3, 3, ch_d)              # right pauldron
		_px(img, 11, 17 + bob, ch_l)                      # centre rivet
		# Re-stamp the glowing chest core on top: the breastplate paints over the
		# accent light drawn earlier, which silently killed the character's signature
		# glow whenever a chestplate was equipped. Keep it (HDR → blooms).
		_disc(img, 13, 17 + bob, 1, k["accent"])

	# Scarf / collar.
	_rect(img, 6, 12 + bob, 10, 2, k["scarf"])
	_rect(img, 6, 12 + bob, 10, 1, k["scarf_l"])
	_px(img, 6, 14 + bob, k["scarf"])
	_px(img, 5, 15 + bob, k["scarf"])

	# Head: hooded + visor (hero) OR bare face (townsfolk).
	if k["face"]:
		_rect(img, 6, 3 + bob, 11, 3, k["hair"])         # hair cap
		_rect(img, 6, 3 + bob, 11, 1, k["hair_l"])
		_rect(img, 7, 5 + bob, 9, 8, k["skin"])          # face
		_rect(img, 7, 5 + bob, 9, 2, k["skin_l"])        # forehead light
		_rect(img, 14, 6 + bob, 2, 7, k["skin_d"])       # shaded cheek
		_px(img, 6, 3 + bob, Color(0, 0, 0, 0))
		_px(img, 16, 3 + bob, Color(0, 0, 0, 0))
		if k["eye_glow"].a > 0.0:                         # corrupted: glowing eyes
			_disc(img, 11, 8 + bob, 1, k["eye_glow"])
			_disc(img, 14, 8 + bob, 1, k["eye_glow"])
		else:
			_px(img, 11, 8 + bob, OUTLINE)               # normal eyes (toward front)
			_px(img, 14, 8 + bob, OUTLINE)
		_rect(img, 9, 12 + bob, 5, 1, k["skin_d"])       # jaw shade
	else:
		_rect(img, 6, 4 + bob, 11, 9, HOOD)
		_rect(img, 6, 4 + bob, 11, 2, HOOD_L)
		_rect(img, 6, 4 + bob, 2, 9, HOOD_L)
		_rect(img, 15, 5 + bob, 2, 8, HOOD_D)
		_px(img, 6, 4 + bob, Color(0, 0, 0, 0))
		_px(img, 16, 4 + bob, Color(0, 0, 0, 0))
		_px(img, 16, 12 + bob, Color(0, 0, 0, 0))
		_rect(img, 8, 11 + bob, 7, 2, HOOD_D)            # breather shadow
		_rect(img, 8, 8 + bob, 8, 2, k["visor"])         # visor slit
		_rect(img, 9, 8 + bob, 3, 1, k["visor_hi"])
		_px(img, 14, 8 + bob, k["visor_hi"])
		_rect(img, 8, 7 + bob, 8, 1, HOOD_D)             # brow shadow

	# Helmet: a plated cap over the crown + cheek guards when head armour is worn.
	# Drawn over the head art but kept clear of the visor/eye band (rows 8-9) so the
	# face still reads through it.
	var helmet: Color = k["helmet"]
	if helmet.a > 0.0:
		var hm_d := helmet.darkened(0.34)
		var hm_l := helmet.lightened(0.28)
		_rect(img, 6, 3 + bob, 11, 5, helmet)            # crown shell
		_rect(img, 6, 3 + bob, 11, 1, hm_l)              # top highlight
		_rect(img, 6, 3 + bob, 2, 5, hm_l)               # lit left side
		_rect(img, 15, 3 + bob, 2, 5, hm_d)              # shaded right side
		_px(img, 6, 3 + bob, Color(0, 0, 0, 0))          # round the corners
		_px(img, 16, 3 + bob, Color(0, 0, 0, 0))
		_rect(img, 6, 10 + bob, 2, 3, helmet)            # left cheek guard
		_rect(img, 15, 10 + bob, 2, 3, hm_d)             # right cheek guard
		_px(img, 11, 4 + bob, hm_l)                      # forehead rivet

	# Front arm + gloved hand.
	var shoulder := Vector2i(14, 15 + bob)
	var hand := Vector2i(16 + arm.x, 21 + bob + arm.y)
	_limb(img, shoulder, hand, 1, suit)
	_limb(img, shoulder, Vector2i(shoulder.x, shoulder.y + 2), 1, suit_l)
	_disc(img, hand.x, hand.y, 1, GLOVE)

	_outline(img)
	return img


## Dark 1px contour + a faint lit rim on the upper-left so the figure pops.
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
