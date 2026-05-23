## CharacterComposer.gd
## Builds the modular Kenney character at runtime from individually-chosen parts
## (skin / hair / face / shirt / pants / shoe), producing animation frames
## (idle / walk1 / walk2 / jump). Used for live character customization.
class_name CharacterComposer

const DIR := "res://assets/charparts/"
const CX := 220
const CANVAS := Vector2i(440, 600)

# Slot option counts (must match the files copied into charparts/)
const COUNTS := { "skin": 8, "hair": 8, "face": 4, "shirt": 8, "pants": 12, "shoe": 7 }

const POSES := {
	"idle":  { "fl": Vector2i(0, 0),   "bl": Vector2i(0, 0),  "fa": 0,   "ba": 0,   "bob": 0 },
	"walk1": { "fl": Vector2i(12, -2), "bl": Vector2i(-12, 0),"fa": 7,   "ba": -7,  "bob": -2 },
	"walk2": { "fl": Vector2i(-12, 0), "bl": Vector2i(12, -2),"fa": -7,  "ba": 7,   "bob": -2 },
	"jump":  { "fl": Vector2i(-6, -14),"bl": Vector2i(6, -10),"fa": -16, "ba": -16, "bob": -4 },
	"mine1": { "fl": Vector2i(0, 0),   "bl": Vector2i(0, 0),  "fa": -40, "ba": 2,   "bob": -1 },
	"mine2": { "fl": Vector2i(0, 0),   "bl": Vector2i(0, 0),  "fa": 18,  "ba": 2,   "bob": 2 },
}

static var _cache: Dictionary = {}


static func _img(file: String) -> Image:
	if _cache.has(file):
		return _cache[file]
	# load() goes through the import system, so it works in exported builds
	# (Image.load_from_file reads the raw .png off disk, which isn't packed).
	var tex := load(DIR + file) as Texture2D
	var im: Image = tex.get_image() if tex != null else null
	_cache[file] = im
	return im


static func _paste(canvas: Image, src: Image, cx: int, cy: int, mirror: bool = false) -> void:
	if src == null:
		return
	var im := src
	if mirror:
		im = src.duplicate()
		im.flip_x()
	canvas.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()),
		Vector2i(cx - im.get_width() / 2, cy - im.get_height() / 2))


static func _render(sel: Dictionary, pose: Dictionary) -> Image:
	var sk := int(sel.get("skin", 0)) + 1
	var head := _img("skin%d_head.png" % sk)
	var neck := _img("skin%d_neck.png" % sk)
	var hand := _img("skin%d_hand.png" % sk)
	var hair := _img("hair%d.png" % int(sel.get("hair", 0)))
	var face := _img("face%d.png" % int(sel.get("face", 0)))
	var shirt := _img("shirt%d.png" % int(sel.get("shirt", 0)))
	var arm := _img("arm%d.png" % int(sel.get("shirt", 0)))
	var hip := _img("pants%d_hip.png" % int(sel.get("pants", 0)))
	var legs := _img("pants%d_leg.png" % int(sel.get("pants", 0)))
	var shoe := _img("shoe%d.png" % int(sel.get("shoe", 0)))

	var fl: Vector2i = pose["fl"]
	var bl: Vector2i = pose["bl"]
	var fa: int = pose["fa"]
	var ba: int = pose["ba"]
	var b: int = pose["bob"]

	var c := Image.create(CANVAS.x, CANVAS.y, false, Image.FORMAT_RGBA8)
	_paste(c, arm,  CX - 62, 250 + ba, true)
	_paste(c, hand, CX - 96, 318 + ba, true)
	_paste(c, legs, CX - 26 + bl.x, 392 + bl.y, true)
	_paste(c, shoe, CX - 48 + bl.x, 500 + bl.y, true)
	_paste(c, legs, CX + 26 + fl.x, 392 + fl.y)
	_paste(c, shoe, CX + 40 + fl.x, 506 + fl.y)
	_paste(c, hip,   CX, 330 + b)
	_paste(c, shirt, CX, 255 + b)
	_paste(c, arm,  CX + 62, 250 + fa + b)
	_paste(c, hand, CX + 96, 318 + fa + b)
	_paste(c, neck,  CX, 176 + b)
	_paste(c, head,  CX, 104 + b)
	_paste(c, face,  CX, 116 + b)
	_paste(c, hair,  CX, 74 + b)
	return c


# Composed art is downsampled to this pixel height, then displayed with a NEAREST
# filter, so the smooth Kenney parts read as chunky pixel-art that matches the
# blocky world (instead of clashing as smooth vector sprites).
const PIXEL_H := 32

# Aetherium-tech signature cyan (kept subtle so the palette stays cohesive, not garish).
const AETHERIUM := Color(0.498, 0.878, 1.0)   # #7fe0ff

## Returns { idle, walk1, walk2, jump, mine1, mine2 : ImageTexture, h : int } or {} on failure.
static func compose(sel: Dictionary) -> Dictionary:
	var rendered := {}
	for pose_name in POSES:
		rendered[pose_name] = _render(sel, POSES[pose_name])
	# Shared crop rect so frames stay aligned
	var rect: Rect2i = rendered["idle"].get_used_rect()
	for k in rendered:
		rect = rect.merge(rendered[k].get_used_rect())
	if rect.size.x <= 0 or rect.size.y <= 0:
		return {}
	# Downscale to a low pixel grid (LANCZOS for clean reduction); display NEAREST.
	var pw := maxi(1, int(round(float(rect.size.x) * PIXEL_H / float(rect.size.y))))
	var out := { "h": PIXEL_H }
	for k in rendered:
		var im: Image = rendered[k].get_region(rect)
		im.resize(pw, PIXEL_H, Image.INTERPOLATE_LANCZOS)
		# The Kenney source art is soft/gradient-shaded; downsampling alone keeps it
		# looking smooth and out-of-place. The pipeline below turns it into deliberate
		# pixel-art: flatten gradients into bands (posterise) -> sculpt volume with a
		# top-down light and a darker underside -> add worn-suit grime + an Aetherium
		# tech accent -> finish with a dual-tone outline (dark anchor + lit top-left
		# rim) so the silhouette pops against the blocky world.
		_posterize(im, 6)
		_shade(im)
		_detail(im)
		out[k] = ImageTexture.create_from_image(_outlined(im))
	return out


## Quantises each colour channel of opaque pixels to `levels` steps.
static func _posterize(im: Image, levels: int) -> void:
	var step := 1.0 / float(levels - 1)
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				im.set_pixel(x, y, Color(0, 0, 0, 0))   # hard-cut alpha (no soft fringe)
				continue
			im.set_pixel(x, y, Color(
				round(c.r / step) * step,
				round(c.g / step) * step,
				round(c.b / step) * step, 1.0))


## Sculpts cheap volume into the flat posterised bands: a single top-down key light.
## For every opaque pixel we measure how far it sits from the silhouette's top edge
## (in its own column) and from its left/right edges (in its own row), then push the
## top + left toward light and the underside + right into shadow. This reads as form
## (rounded head, lit shoulders, shadowed legs/underside) instead of flat stickers.
static func _shade(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	# Per-column: first/last opaque row.  Per-row: first/last opaque column.
	var col_top := PackedInt32Array(); col_top.resize(w); col_top.fill(-1)
	var col_bot := PackedInt32Array(); col_bot.resize(w); col_bot.fill(-1)
	var row_lft := PackedInt32Array(); row_lft.resize(h); row_lft.fill(-1)
	var row_rgt := PackedInt32Array(); row_rgt.resize(h); row_rgt.fill(-1)
	for y in range(h):
		for x in range(w):
			if im.get_pixel(x, y).a < 0.5:
				continue
			if col_top[x] < 0: col_top[x] = y
			col_bot[x] = y
			if row_lft[y] < 0: row_lft[y] = x
			row_rgt[y] = x
	for y in range(h):
		if row_lft[y] < 0:
			continue
		var rw: float = maxf(1.0, float(row_rgt[y] - row_lft[y]))
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var ch: float = maxf(1.0, float(col_bot[x] - col_top[x]))
			# 0 at top of the column → 1 at the bottom.
			var vy: float = clampf(float(y - col_top[x]) / ch, 0.0, 1.0)
			# -1 at the left edge of the row → +1 at the right edge.
			var hx: float = (float(x - row_lft[y]) / rw) * 2.0 - 1.0
			# Light from upper-left: bright cap on top, deepening shadow underneath,
			# plus a gentle left-lit / right-shadowed gradient for roundness.
			var f := 0.0
			f += (0.5 - vy) * 0.34          # top lit, bottom shaded
			f += -hx * 0.10                 # left lit, right shaded
			if vy > 0.84: f -= 0.10         # firm contact shadow at the very base
			if vy < 0.12: f += 0.10         # crisp highlight along the top rim
			var shaded := c
			if f >= 0.0:
				shaded = c.lightened(minf(f, 0.5))
			else:
				shaded = c.darkened(minf(-f, 0.5))
			im.set_pixel(x, y, Color(shaded.r, shaded.g, shaded.b, 1.0))


## Adds outfit character: a worn / patched look on the mid-body via a sparse ordered
## dither of darker grime, and a single bright Aetherium tech band high on the torso
## (chest panel / collar) so every character reads as scrap-tech survivors with one
## cohesive cyan accent. Subtle by design — one accent row, not a costume.
static func _detail(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var top := PackedInt32Array(); top.resize(w); top.fill(-1)
	var bot := PackedInt32Array(); bot.resize(w); bot.fill(-1)
	for x in range(w):
		for y in range(h):
			if im.get_pixel(x, y).a >= 0.5:
				if top[x] < 0: top[x] = y
				bot[x] = y
	# Overall body extent (used to place the torso band by fraction of height).
	var y0 := h
	var y1 := 0
	for x in range(w):
		if top[x] >= 0:
			y0 = mini(y0, top[x])
			y1 = maxi(y1, bot[x])
	if y1 <= y0:
		return
	var span: float = float(y1 - y0)
	for y in range(h):
		var fy: float = (float(y - y0)) / span      # 0 head → 1 feet
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.5:
				continue
			# Worn grime: scatter slightly darkened patches across the suit body so it
			# looks used, not factory-fresh. Ordered 2x2 dither keeps it pixel-crisp.
			if fy > 0.40 and fy < 0.92 and ((x + y * 2) % 7 == 0 or (x * 3 + y) % 11 == 0):
				var g := c.darkened(0.16)
				im.set_pixel(x, y, Color(g.r, g.g, g.b, 1.0))
				continue
			# Aetherium accent: one lit cyan band across the upper chest / collar.
			# Slightly HDR (>1) so the tech accent gives a faint bloom and the
			# character reads as a scrap-tech survivor at a glance.
			if fy >= 0.30 and fy <= 0.37:
				var lit := minf(1.45, 0.78 + 0.14 * sin(float(x)))
				var a := AETHERIUM
				im.set_pixel(x, y, Color(a.r * lit, a.g * lit, a.b * lit, 1.0))


## Returns a copy with a dual-tone 1px outline around the silhouette, drawn into the
## transparent pixels that touch an opaque one. Edges lit from the upper-left get a
## brighter rim (pop), the rest get a dark anchor line (reads as a clean sticker).
static func _outlined(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var dst := src.duplicate()
	var dark := Color(0.07, 0.06, 0.10, 1.0)
	var rim := Color(0.52, 0.58, 0.70, 1.0)   # brighter lit rim → silhouette pops vs busy backgrounds
	for y in range(h):
		for x in range(w):
			if src.get_pixel(x, y).a >= 0.5:
				continue
			var touches := false
			# Lit if the solid pixel it borders lies down/right of it (i.e. this empty
			# pixel is on the up/left edge facing the key light).
			var lit := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and src.get_pixel(nx, ny).a >= 0.5:
					touches = true
					if d.x > 0 or d.y > 0:
						lit = true
			if touches:
				dst.set_pixel(x, y, rim if lit else dark)
	return dst
