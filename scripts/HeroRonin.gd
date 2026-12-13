## Core-9 scout. Pixel poses are rasterised once, on appearance changes.
## Save slots keep their original indices. Poses use a single shared hand anchor
## for the articulated forearm and held item, including mirrored frames.
class_name HeroRonin

const W := 32
const H := 36
const OUTLINE := Color("#101425")
const INK := Color("#192437")
const GOLD := Color("#ffb654")
const COPPER := Color("#a45731")
const ICE := Color("#86fff1")
const TEAL := Color("#289eac")
const WHITE := Color("#fff0ce")

const HAIR := [
	Color("#da3d38"), Color("#c6cddf"), Color("#30243a"), Color("#dcaa4f"),
	Color("#784228"), Color("#30b5ad"), Color("#9253bf"), Color("#f2e9f8"),
]
const CLOTH := [
	Color("#214052"), Color("#304875"), Color("#752539"),
	Color("#285041"), Color("#555969"), Color("#55346a"),
]
const TRIM := [
	Color("#a92e39"), Color("#325c9a"), Color("#2d7149"),
	Color("#72368b"), Color("#b48330"), Color("#313343"), Color("#247d83"),
]
const SKIN := [
	Color("#f4c9a0"), Color("#e4b188"), Color("#ce9267"),
	Color("#aa7150"), Color("#815337"), Color("#5f4030"),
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

# Feet are measured at the sole, hands at the grip. The last three values are
# shoulder lean, vertical compression and the trailing scarf's vertical offset.
# Positive y points down. The planted foot is always at y=33.
enum { FOOT, FAR_FOOT, HAND, FAR_HAND, LEAN, BOB, TAIL }
const POSES := {
	"idle":    [Vector2i(13,33), Vector2i(19,33), Vector2i(16,23), Vector2i(21,22), 0,0,4],
	"breathe": [Vector2i(13,33), Vector2i(19,33), Vector2i(16,22), Vector2i(21,21), 0,-1,6],
	"blink":   [Vector2i(13,33), Vector2i(19,33), Vector2i(16,23), Vector2i(21,22), 0,0,5],
	# Contact, weight, passing, flight. The arms counter-rotate with the feet.
	"walk1":   [Vector2i(23,33), Vector2i(9,30),  Vector2i(8,20),  Vector2i(24,16), 2,0,0],
	"load1":   [Vector2i(17,33), Vector2i(9,28),  Vector2i(9,22),  Vector2i(24,18), 2,1,1],
	"pass1":   [Vector2i(11,33), Vector2i(16,29), Vector2i(15,23), Vector2i(21,21), 2,0,2],
	"lift1":   [Vector2i(8,31),  Vector2i(21,30), Vector2i(21,19), Vector2i(14,20), 2,-1,1],
	"walk2":   [Vector2i(9,30),  Vector2i(23,33), Vector2i(22,16), Vector2i(12,19), 2,0,-1],
	"load2":   [Vector2i(9,28),  Vector2i(17,33), Vector2i(21,18), Vector2i(14,22), 2,1,0],
	"pass2":   [Vector2i(16,29), Vector2i(11,33), Vector2i(16,23), Vector2i(20,21), 2,0,2],
	"lift2":   [Vector2i(21,30), Vector2i(8,31),  Vector2i(10,21), Vector2i(24,18), 2,-1,1],
	"rise":    [Vector2i(11,33), Vector2i(19,28), Vector2i(10,21), Vector2i(23,11), 1,-1,6],
	"jump":    [Vector2i(10,30), Vector2i(19,28), Vector2i(8,19),  Vector2i(23,12), 1,-1,4],
	"apex":    [Vector2i(11,28), Vector2i(20,30), Vector2i(7,17),  Vector2i(25,15), 1,0,1],
	"fall":    [Vector2i(12,31), Vector2i(21,33), Vector2i(6,13),  Vector2i(25,13), 0,0,-4],
	"brace":   [Vector2i(11,33), Vector2i(21,33), Vector2i(7,17),  Vector2i(25,17), 1,1,-6],
	"land":    [Vector2i(11,33), Vector2i(21,33), Vector2i(17,30), Vector2i(25,23), 3,5,-4],
	"recover": [Vector2i(12,33), Vector2i(20,33), Vector2i(13,26), Vector2i(23,23), 2,2,0],
	"brake":   [Vector2i(9,33),  Vector2i(21,33), Vector2i(7,20),  Vector2i(21,20),-2,2,0],
	"dash":    [Vector2i(6,31),  Vector2i(17,30), Vector2i(8,18),  Vector2i(26,19), 5,3,-3],
	"dashout": [Vector2i(9,32),  Vector2i(21,31), Vector2i(9,20),  Vector2i(24,19), 3,1,-1],
	"hurt":    [Vector2i(13,33), Vector2i(21,30), Vector2i(15,18), Vector2i(21,15),-3,1,-2],
	"hang":    [Vector2i(13,33), Vector2i(19,30), Vector2i(17,10), Vector2i(21,9), -1,0,4],
	"ride":    [Vector2i(14,31), Vector2i(22,31), Vector2i(18,21), Vector2i(23,19), 1,2,2],
	"swim":    [Vector2i(10,31), Vector2i(22,29), Vector2i(7,15),  Vector2i(24,21), 1,0,0],
	"stroke":  [Vector2i(12,32), Vector2i(19,32), Vector2i(12,23), Vector2i(25,17), 1,-1,-2],
	"swim2":   [Vector2i(20,29), Vector2i(10,31), Vector2i(20,20), Vector2i(22,14), 1,0,-1],
	"paddle":  [Vector2i(17,31), Vector2i(12,31), Vector2i(17,15), Vector2i(22,22), 1,1,2],
	"climb":   [Vector2i(17,33), Vector2i(20,28), Vector2i(20,11), Vector2i(23,18), 1,0,3],
	"grip1":   [Vector2i(18,31), Vector2i(20,30), Vector2i(21,14), Vector2i(22,15), 1,-1,4],
	"climb2":  [Vector2i(19,28), Vector2i(18,33), Vector2i(20,19), Vector2i(22,10), 1,0,5],
	"grip2":   [Vector2i(17,31), Vector2i(19,31), Vector2i(19,15), Vector2i(24,16), 1,-1,3],
	"mine1":   [Vector2i(12,33), Vector2i(20,33), Vector2i(10,12), Vector2i(21,21),-1,0,4],
	"reach":   [Vector2i(12,33), Vector2i(20,33), Vector2i(14,9),  Vector2i(23,19), 0,-1,4],
	"mine2":   [Vector2i(12,33), Vector2i(20,33), Vector2i(22,14), Vector2i(21,21), 2,0,0],
	"mine3":   [Vector2i(11,33), Vector2i(21,33), Vector2i(23,23), Vector2i(21,22), 3,2,-1],
	"return":  [Vector2i(12,33), Vector2i(20,33), Vector2i(19,24), Vector2i(21,22), 1,1,1],
}

const CLIPS := {
	"idle": ["idle", "breathe", "blink"],
	"walk": ["walk1", "load1", "pass1", "lift1", "walk2", "load2", "pass2", "lift2"],
	"jump": ["rise", "jump", "apex", "fall", "brace"],
	"landing": ["land", "recover"], "brake": ["brake"],
	"dash": ["dash", "dashout"], "hurt": ["hurt"], "hang": ["hang"], "ride": ["ride"],
	"swim": ["swim", "stroke", "swim2", "paddle"],
	"climb": ["climb", "grip1", "climb2", "grip2"],
	"attack": ["mine1", "reach", "mine2", "mine3", "return"],
}


static func grip(animation: StringName, frame: int) -> Vector2:
	if animation == &"moving_attack":
		animation = &"attack"
		frame = frame / CLIPS.walk.size()
	var pose: String = CLIPS[animation][frame]
	return Vector2(POSES[pose][HAND]) + Vector2(0.5, 0.5) - Vector2(W, H) * 0.5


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


static func compose(sel := {}, armour := {}, include_strikes := false) -> Dictionary:
	var kit := resolve(sel)
	kit.merge(armour)
	var out := { "h": H }
	for pose_name in POSES:
		out[pose_name] = ImageTexture.create_from_image(_render(pose_name, kit))
	if include_strikes:
		# Bake the 5 × 8 combinations once. Legs follow distance, the upper
		# body follows tool timing. The menu needs only the single poses.
		var moving: Array[Texture2D] = []
		for action in CLIPS.attack:
			for stride in CLIPS.walk:
				moving.append(ImageTexture.create_from_image(_render(action, kit, stride)))
		out["moving_attack"] = moving
	return out


static func texture(sel := {}) -> Texture2D:
	return ImageTexture.create_from_image(_render("idle", resolve(sel)))


# A stroke is a chain of square dabs on the pixel grid. All limbs have two
# segments, so feet can plant while knees flex and the shoulders keep moving.
static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


static func _stroke(img: Image, a: Vector2i, b: Vector2i, w: int, c: Color) -> void:
	var span := maxi(1, maxi(absi(a.x - b.x), absi(a.y - b.y)))
	var step := Vector2(b - a) / float(span)
	var pt := Vector2(a)
	var r := w >> 1
	for i in range(span + 1):
		_rect(img, roundi(pt.x) - r, roundi(pt.y) - r, w, w, c)
		pt += step


static func _stamp(img: Image, x: int, y: int, rows: Array, colors: Dictionary) -> void:
	for row in rows:
		for i in range(row.length()):
			if row[i] != ".":
				img.set_pixel(x+i, y, colors[row[i]])
		y += 1


static func _render(key: String, kit: Dictionary, stride: String = "") -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var p: Array = POSES[key]
	var legs: Array = p if stride.is_empty() else POSES[stride]
	var tilt: int = p[LEAN]
	var b: int = p[BOB]
	var chest := Vector2i(16 + roundi(tilt * 0.65), 16+b)
	var hip := Vector2i(16, 23 + roundi(b * 0.65))
	var head := Vector2i(16+tilt, 2+b)
	var neckline := chest + Vector2i(-4, -2)
	var scarf := Vector2i(maxi(tilt + 3, 2), neckline.y + int(p[TAIL]))
	# Split scarf, lit upper edge and a secondary, slightly delayed hem.
	var cloth: Color = kit["jacket"]
	var accent := GOLD if kit["top"] == 0 else cloth.lightened(0.45)
	_stroke(img, neckline + Vector2i(0,2), scarf + Vector2i(3,3), 2, accent.darkened(0.38))
	_stroke(img, neckline, scarf, 3, accent.darkened(0.21))
	_stroke(img, neckline - Vector2i(0,1), scarf - Vector2i(0,1), 1, accent)
	_rect(img, scarf.x, scarf.y, 2, 1, WHITE)
	_arm(img, chest + Vector2i(3,1), p[FAR_HAND], kit, true)
	_leg(img, hip + Vector2i(2,0), legs[FAR_FOOT], kit, true)
	_leg(img, hip - Vector2i(2,0), legs[FOOT], kit, false)
	_body(img, chest, hip, kit)
	_head(img, head.x, head.y, kit, key in ["blink", "land", "hurt"])
	# Wrap the collar below the chin, leaving the face free.
	_stroke(img, neckline, chest + Vector2i(3,-1), 3, accent.darkened(0.28))
	_stroke(img, neckline, chest + Vector2i(3,-1), 1, accent)
	_rect(img, neckline.x, neckline.y-1, 3, 1, WHITE)
	_arm(img, chest + Vector2i(-3,1), p[HAND], kit, false)
	_outline(img)
	return img


static func _head(img: Image, x: int, y: int, kit: Dictionary, closed: bool) -> void:
	var hair: Color = kit["hair"]
	var skin: Color = kit["skin"]
	var sh := hair.darkened(0.40).lerp(INK, 0.23)
	var hi := hair.lerp(Color("#ffd485"), 0.34)
	var face := { "D": skin.darkened(0.25), "S": skin, "L": skin.lightened(0.18),
		"T": skin.lerp(Color("#df5a3a"), 0.34), "H": sh, "K": OUTLINE, "W": WHITE }
	_stamp(img, x-4, y+4, [
		"HHDDSSSSSL", "HDDSSSHHHL", "HHDSSSSSSL", "HDDSSTSSSL",
		"HHDDSTTSLL", ".HDDSSSSSD", "...DDSSSDS", "....DDSSD.",
	], face)
	_rect(img, x+3, y+6, 2, 1 if closed else 3, OUTLINE)
	if not closed:
		_rect(img, x+3, y+6, 1, 1, WHITE)
		_rect(img, x+3, y+8, 1, 1, TEAL)
	_rect(img, x+6, y+8, 1, 1, skin.lightened(0.14))
	_rect(img, x+4, y+10, 1, 1, skin.darkened(0.42))

	var ramp := { "D": sh, "R": hair, "H": hi, "W": hair.lightened(0.48) }
	match kit["hairstyle"]:
		0: # Side-swept crest with a broken sunlit edge
			_stamp(img, x-7, y, [
				"....HH..HHH...", "..DHRRHHHHRRH.", ".DHHRRRRRRRRRH", "RRRRRDRRRDRRR.",
				".DRRDRDDRRDDR.", ".DRDDDDDRD.D..", "DDRDDD..D.....", ".DDDD.........",
				"..DD..........", ".DD...........", "..D...........",
			], ramp)
		1:
			_stamp(img, x-7, y, [
				".H...H..H..H..", ".RH.HR.HR.HRH.", "DRRHRRHRRRRRH.", "DRRRRRRRDRRRRR",
				".DRRDRRDDDD...", "DDDDDDD.......", ".DDD..........", ".DD...........",
			], ramp)
		2:
			_stroke(img, Vector2i(x-5,y+4), Vector2i(x-9,y+10), 4, sh)
			_stroke(img, Vector2i(x-7,y+8), Vector2i(x-8,y+15), 3, hair)
			_rect(img, x-9, y+9, 1, 4, hi)
			_rect(img, x-7, y+5, 2, 2, GOLD)
			_stamp(img, x-5, y+1, ["..HHHHHHH..", ".HRRRRRRRH.", "HRRRRRRRRRH",
				"RRRRRRDDDRR", "DRDDDDD...D", "DDDD.......", "DDD........"], ramp)
		3:
			_stamp(img, x-5, y+2, ["..HHHHHHHH.", ".HRRRRRRRRH", "HRRRRDDDDRD",
				"RRRDD.....D", "DRD........", "DD.........", "DD........."], ramp)
		4:
			_rect(img, x-5, y+4, 11, 2, sh)
			_rect(img, x-5, y+5, 3, 4, sh)
			_stamp(img, x-2, y, [".HHHHHH", "HRRRRRR", "HRRRRR.", "DRRRDD.", "DDDD..."], ramp)
		5:
			_rect(img, x-6, y+5, 5, 11, sh)
			_rect(img, x-6, y+6, 2, 9, hair)
			_rect(img, x-6, y+7, 1, 5, hi)
			_stamp(img, x-6, y, ["....HHHHHH..", "..HHHRRRRRH.", ".HRRRRRRRRRH",
				"HRRRRRDRRRRR", "RRRRRDD.DRRR", "DRRRDD...DDR", "DRRDD......D", "DDRD........"], ramp)

	# The sensor is slotted into the headband, so equipped metal reads on
	# every hairstyle without removing the player's chosen hair and skin.
	if kit.has("helmet"):
		var helm: Color = kit["helmet"]
		_stamp(img, x-6, y, ["...HHHHHHH...", ".HHMMMMMMMH..", "HMMMMMMMMMMH.",
			"MMDDDDDDDDDDH", "MDDMMMMMMMMMM", "DDD..........", "DD..........."],
			{"D":helm.darkened(0.45), "M":helm, "H":helm.lightened(0.4)})
	_rect(img, x-6, y+5, 5, 2, INK)
	_rect(img, x-6, y+5, 3, 1, COPPER)
	_stamp(img, x-5, y+6, [".AA.", "AQQK", "AWWK", ".KK."],
		{"A":GOLD, "K":INK, "Q":TEAL, "W":ICE})


static func _body(img: Image, c: Vector2i, hip: Vector2i, kit: Dictionary) -> void:
	var cloth: Color = kit["jacket"]
	var dark := cloth.darkened(0.42)
	var light := cloth.lightened(0.23)
	var top: int = kit["top"]
	var x := c.x
	var y := c.y
	_stroke(img, c + Vector2i(0,2), hip - Vector2i(0,3), 9, cloth)
	_stroke(img, c + Vector2i(3,1), hip + Vector2i(3,-2), 3, dark)
	_stroke(img, c - Vector2i(3,0), hip - Vector2i(3,2), 2, light)
	match top:
		0: # Expedition harness, relay clasp and lower trim
			_stroke(img, c - Vector2i(2,0), hip + Vector2i(2,-1), 2, INK)
			_stroke(img, c - Vector2i(2,0), hip + Vector2i(2,-1), 1, COPPER)
			_rect(img, x+1, y+2, 3, 3, TEAL)
			_rect(img, x+1, y+2, 2, 2, ICE)
		1:
			_stroke(img, c + Vector2i(1,0), hip + Vector2i(1,-2), 1, light)
			_rect(img, x+1, y+2, 1, 2, GOLD)
		2:
			_rect(img, x-5, y-2, 3, 5, light)
			_rect(img, x-1, y+2, 1, 2, WHITE)
			_rect(img, x+3, y+2, 1, 2, WHITE)
			_rect(img, hip.x-1, hip.y-3, 5, 2, dark)
		3:
			_stroke(img, c + Vector2i(1,0), hip + Vector2i(1,-2), 3, WHITE)
			_rect(img, x+1, y+2, 1, 1, GOLD)
		4:
			_rect(img, x, y+1, 3, 2, TEAL)
			_rect(img, x+1, y+2, 1, 2, ICE)
		5:
			_rect(img, hip.x-5, hip.y, 9, 5, cloth)
			_rect(img, hip.x-5, hip.y+4, 9, 1, light)
			_rect(img, hip.x+2, hip.y, 2, 5, dark)
			_rect(img, hip.x+1, hip.y-5, 1, 10, dark)
			_rect(img, x+1, y+2, 1, 1, GOLD)
	if kit.has("chest_armor"):
		var plate: Color = kit["chest_armor"]
		_stamp(img, x-3, y, ["HHHHHHH.", "MMMMMMMH", "DMDDQDDM", ".DMQQQMD", "..DDQDD."],
			{"D":plate.darkened(0.5),"H":plate.lightened(0.45),"M":plate,"Q":ICE})
	_rect(img, hip.x-4, hip.y-1, 9, 2, INK)
	_rect(img, hip.x-4, hip.y-1, 3, 2, COPPER)
	_rect(img, hip.x+1, hip.y-1, 2, 2, GOLD)
	_rect(img, hip.x+2, hip.y, 1, 1, COPPER)


static func _arm(img: Image, shoulder: Vector2i, hand: Vector2i, kit: Dictionary, far: bool) -> void:
	var top: int = kit["top"]
	var sleeve: Color = WHITE if top == 3 else kit["jacket"]
	var skin: Color = kit["skin"]
	if far:
		sleeve = sleeve.darkened(0.34)
		skin = skin.darkened(0.32)
	var elbow := (shoulder + hand) / 2
	var delta := hand - shoulder
	elbow += Vector2i(-1 if delta.x >= 0 else 1, 2 if absi(delta.y) < 5 else 0)
	_stroke(img, shoulder, elbow, 4, sleeve.darkened(0.28))
	_stroke(img, shoulder, elbow, 3, sleeve)
	_stroke(img, elbow, hand, 3, skin if top == 4 else sleeve.darkened(0.16))
	if not far:
		var guard: Color = kit.get("chest_armor", sleeve)
		_rect(img, shoulder.x-2, shoulder.y-2, 4, 1, guard.lightened(0.39))
		_rect(img, shoulder.x-2, shoulder.y-1, 4, 2, guard)
		_rect(img, shoulder.x-2, shoulder.y, 2, 1, GOLD)
		var cuff := Vector2i(Vector2(hand).lerp(Vector2(elbow), 0.43).round())
		_rect(img, cuff.x-2, cuff.y-1, 4, 3, INK)
		_rect(img, cuff.x-2, cuff.y-1, 3, 1, TEAL)
		_rect(img, cuff.x-2, cuff.y, 2, 1, ICE)
	_rect(img, hand.x-1, hand.y-1, 3, 3, skin.darkened(0.3))
	_rect(img, hand.x, hand.y-1, 2, 2, skin)


static func _leg(img: Image, hip: Vector2i, foot: Vector2i, kit: Dictionary, far: bool) -> void:
	var trim: Color = kit["trim"]
	var skin: Color = kit["skin"]
	var style: int = kit["pants"]
	var shoes: int = kit["shoes"]
	if far:
		trim = trim.darkened(0.39)
		skin = skin.darkened(0.34)
	var ankle := foot - Vector2i(0, 2)
	var knee := (hip + ankle) / 2
	knee.x += clampi(10 - (foot.y - hip.y), 1, 4)
	var size := 5 if style == 1 else 4
	_stroke(img, hip, knee, size, trim.darkened(0.25))
	_stroke(img, hip, knee, size-1, trim)
	_stroke(img, knee, ankle, size-1, skin if style >= 2 else trim.darkened(0.28))
	if not far and style < 2:
		_rect(img, knee.x-1, knee.y-1, 3, 1, trim.lightened(0.23))
	if style == 3 and not far:
		_rect(img, 12, hip.y, 8, 3, trim)
		_rect(img, 11, hip.y+3, 10, 2, trim)
		_rect(img, 11, hip.y+4, 10, 1, trim.darkened(0.28))
	if kit.has("legs_armor"):
		var plate: Color = kit["legs_armor"]
		_rect(img, knee.x-2, knee.y-1, 5, 3, plate.darkened(0.44))
		_rect(img, knee.x-1, knee.y-1, 4, 2, plate.darkened(0.2) if far else plate)
		_rect(img, knee.x, knee.y-1, 3, 1, plate.lightened(0.35))
	var x := foot.x
	var y := foot.y
	var boot := [COPPER, trim, Color("#47323c"), skin]
	var col: Color = boot[shoes]
	_rect(img, x-2, y-2, 4, 3, col.darkened(0.27))
	_rect(img, x+1, y-1, 3, 2, col)
	_rect(img, x-2, y, 6, 1, WHITE.darkened(0.32 if far else 0.0) if shoes == 1 else OUTLINE)
	if shoes == 0:
		_rect(img, x-2, y-4, 4, 3, trim.darkened(0.22))
		_rect(img, x-2, y-4, 4, 1, COPPER if far else GOLD)
		_rect(img, x+1, y-2, 2, 1, trim.lightened(0.25))
	elif shoes == 3:
		_rect(img, x+1, y-1, 1, 1, INK)
	elif not far:
		_rect(img, x+1, y-2, 2, 1, col.lightened(0.5))


# Keep a dark silhouette in daylight. At night the blue rim on the upper
# edges picks the hero out of the terrain without a white halo.
static func _outline(img: Image) -> void:
	var source := img.duplicate() as Image
	for y in range(H):
		for x in range(W):
			if source.get_pixel(x,y).a > 0.5:
				continue
			if y+1 < H and source.get_pixel(x,y+1).a > 0.5:
				img.set_pixel(x,y, Color("#343f57"))
			elif (x+1 < W and source.get_pixel(x+1,y).a > 0.5) or (x > 0 and source.get_pixel(x-1,y).a > 0.5) or (y > 0 and source.get_pixel(x,y-1).a > 0.5):
				img.set_pixel(x,y, OUTLINE)
