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
		# The Kenney source art is soft/gradient-shaded; downsampling alone keeps
		# it looking smooth and out-of-place. Posterising flattens the gradients
		# into flat bands and a dark outline gives the hard "sticker" silhouette —
		# together they read as crisp pixel-art matching the blocky world.
		_posterize(im, 5)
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


## Returns a copy with a 1px dark outline around the silhouette (drawn into the
## transparent pixels that touch an opaque one).
static func _outlined(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var dst := src.duplicate()
	var line := Color(0.07, 0.06, 0.10, 1.0)
	for y in range(h):
		for x in range(w):
			if src.get_pixel(x, y).a >= 0.5:
				continue
			var touches := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and src.get_pixel(nx, ny).a >= 0.5:
					touches = true
					break
			if touches:
				dst.set_pixel(x, y, line)
	return dst
