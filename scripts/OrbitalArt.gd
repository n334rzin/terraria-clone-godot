## Hand-designed, deterministic pixel masks for the Core-9 skyline.
## Baked in memory once per process, shared by title screen and gameplay.
## R = palette position, G = luminous accent, B = reflected light, A = coverage.
extends RefCounted

const W := 1024
const H := 144
const HALF := Vector2(124, 76)
const RADIUS := 48.0

static var _cache := {}
var _rng := RandomNumberGenerator.new()


func textures() -> Dictionary:
	if _cache.is_empty():
		_rng.seed = 9237901
		_cache = {
			"satellite": _moon(),
			"cirrus": _clouds(),
			"alpine": _mountains(),
			"citadel": _ruins(),
			"conifers": _grove(false),
			"mesa": _grove(true),
			"starlight": _stars(),
		}
	return _cache


func _stars() -> Texture2D:
	var img := Image.create(768, 320, false, Image.FORMAT_RGBA8)
	for i in 940:
		var x := _rng.randi_range(2, 765)
		var y := _rng.randi_range(2, 317)
		var tint := _rng.randf()
		var phase := _rng.randf()
		var opacity := _rng.randf_range(0.23, 0.72)
		if i < 28:
			for arm in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				img.set_pixel(x + arm.x, y + arm.y, Color(0.28, phase, tint))
				if i < 7:
					img.set_pixel(x + 2 * arm.x, y + 2 * arm.y, Color(0.10, phase, tint))
			opacity = 1.0
		img.set_pixel(x, y, Color(opacity, phase, tint))
	return ImageTexture.create_from_image(img)


## Shattered satellite and broken elliptical debris lanes. We paint the rear
## arc first, then the three plates, then the nearer half of the same orbit.
func _moon() -> Texture2D:
	var img := Image.create(int(HALF.x * 2), int(HALF.y * 2), false, Image.FORMAT_RGBA8)
	_orbit(img, false)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.086
	noise.seed = 4503
	var light := Vector3(-0.68, -0.68, 0.28).normalized()
	for iy in range(-49, 50):
		for ix in range(-49, 50):
			var x := float(ix)
			var y := float(iy)
			var p := Vector2(x, y) / RADIUS
			var d := p.length()
			if d > 1.0:
				continue
			var nz := sqrt(maxf(0.0, 1.0 - d * d))
			var normal := Vector3(p.x, p.y, nz)
			var n := noise.get_noise_3d(x, y, nz * RADIUS)
			var fissure := x + y * 0.69 + 3.2 * sin(y * 0.29) + 1.7 * cos(y * 0.66) + n * 4.6 - 2.0
			var fracture := y + x * 0.27 + 2.5 * sin(x * 0.31) - 1.0 - n * 5.5
			var gap := minf(absf(fissure), absf(fracture) if fissure < 0.0 else 100.0)
			# Offset sections in three directions. Their negative spaces expose the sky.
			var slide := Vector2(5, 3) if fissure > 0 else (Vector2(-2, 1) if fracture > 0 else Vector2(-1, -1))
			if fissure > 0:
				var crumbling := fissure * 0.025 + noise.get_noise_2d(x * 0.57 + 75.0, y * 0.67) + 0.17 * n
				if crumbling > 0.71:
					continue
				if crumbling > 0.57:
					gap = minf(gap, 0.95 + n)
			var at := Vector2i(HALF + Vector2(x, y) + slide)
			var sun := normal.dot(light) - 0.30
			var lit := 0.13 + smoothstep(-0.30, 0.92, sun + n * 0.16) * 0.70
			var land := noise.get_noise_3d(x * 0.70, y * 1.12, nz * 35.0)
			var band := noise.get_noise_2d(x * 0.34, y * 1.55 + x * 0.45 - nz * 10.0)
			# Terraces, glacial plates, cloud bands and small chains of settlements.
			if land + band * 0.27 > 0.05:
				lit += 0.11 if land > 0.28 else 0.065
			if land < -0.20:
				lit -= 0.08
			if band > 0.34:
				lit += 0.16
			lit = floorf(lit * 11.0) / 11.0
			lit += clampf((d - 0.89) * 6.0, 0.0, 0.35)
			var glow := 0.0
			if sun < 0.0 and absf(land) < 0.06 and _rng.randf() < 0.19:
				glow = _rng.randf_range(0.24, 0.62)
			if gap < 3.0:
				lit = maxf(lit * 0.50, 0.11)
				glow = (1.0 - smoothstep(0.0, 3.5, gap)) * 0.45
			if gap < 0.75:
				glow = 1.0
			elif d > 0.976:
				glow = 0.16 + 0.72 * maxf(0.0, sun)
			img.set_pixelv(at, Color(clampf(lit, 0.0, 1.0), glow, 0.0))
	for i in 160:
		var pt := Vector2.from_angle(_rng.randf_range(0.0, TAU))
		var loc := Vector2i(HALF + pt * _rng.randf_range(54.0, 70.0))
		var r := _rng.randi_range(1, 3) if i < 24 else 1
		img.fill_rect(Rect2i(loc, Vector2i(r, r)), Color(_rng.randf_range(0.14, 0.80), 0.12, 0.0, 0.68))
		if r > 1:
			img.set_pixelv(loc, Color(1.0, 0.76, 0.0))
	_orbit(img, true)
	return ImageTexture.create_from_image(img)


func _orbit(img: Image, front: bool) -> void:
	var radii := [88.0, 91.0, 99.0, 104.0]
	for lane in radii.size():
		for j in 500:
			var a := PI * (float(j) / 500.0 + (0.0 if front else 1.0))
			if lane != 2 and (sin(6.0 * a + lane) + 0.37 * sin(27.0 * a)) > 0.78:
				continue
			if lane != 2 and _rng.randf() < 0.58:
				continue
			var spread := _rng.randf_range(-2, 2) if lane == 3 else 0.0
			var r: float = radii[lane] + spread
			var at := Vector2i(HALF + Vector2(cos(a), sin(a) * 0.156).rotated(-0.345) * r)
			var strength := (0.95 if lane == 2 else 0.39) * (1.0 if front else 0.70)
			var side := (cos(a) + 1) * 0.5
			var size := 2 if lane == 3 and _rng.randf() < 0.07 else 1
			img.fill_rect(Rect2i(at, Vector2i(size, size)), Color(side, 0, 1, strength))


## Axis-aligned strokes form a seamless panorama. Only X wraps.
func _bar(img: Image, x: int, y: int, width: int, h: int, color: Color) -> void:
	if width < 1 or h < 1 or y >= H or y + h <= 0:
		return
	x = posmod(x, W)
	if x + width > W:
		img.fill_rect(Rect2i(0, y, x + width - W, h), color)
	img.fill_rect(Rect2i(x, y, width, h), color)


func _clouds() -> Texture2D:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for i in 14:
		var x := i * 76 + _rng.randi_range(-26, 26)
		var y := _rng.randi_range(43, 105)
		var big := i % 2 == 0 or i % 5 == 0
		var w := _rng.randi_range(42, 61) if big else _rng.randi_range(18, 35)
		var h := _rng.randi_range(16, 32) if big else _rng.randi_range(4, 10)
		for j in 6:
			var streak := _rng.randi_range(5, w)
			_bar(img, x + _rng.randi_range(-w * 2, w), y + _rng.randi_range(-h, 6), streak, _rng.randi_range(1, 2), Color(0.8, 0, 0, 0.34))
		# Cluster arcs on top of one flat cloud base, with a bevel on the sun side.
		var lobes: Array[Vector3] = []
		for j in 11:
			var offset := _rng.randf_range(-0.91, 0.91)
			var radius := float(h) * (1.0 - offset * offset) * _rng.randf_range(0.32, 0.94)
			lobes.append(Vector3(offset * w, radius, radius * _rng.randf_range(0.62, 1.25)))
		for j in range(-w, w):
			var profile := 1.0
			for lobe in lobes:
				var u := (j - lobe.x) / lobe.z
				if absf(u) < 1.0:
					profile = maxf(profile, lobe.y * sqrt(1.0 - u * u))
			var ht := roundi(profile * 0.88 + _rng.randf_range(0.0, 1.3)) + 1
			var top := y - ht
			var edge := 1 + floori((sin(j * 0.31) + 1.2) * ht * 0.19)
			_bar(img, x+j, top, 1, ht, Color(0.14, 0, 0, 0.78))
			_bar(img, x+j, top, 1, int(ht * 0.63), Color(0.56, 0, 0, 0.86))
			_bar(img, x+j, top, 1, edge, Color(0.86, 0, 0, 0.95))
			if j < 0 or ht > 8:
				img.set_pixel(posmod(x + j, W), top, Color.WHITE)
		for j in 5:
			_bar(img, x + _rng.randi_range(-w, 0), y - _rng.randi_range(1, maxi(h / 3, 2)), _rng.randi_range(4, w), 1, Color(0.72, 0, 0, 0.72))
	return ImageTexture.create_from_image(img)


## Fractured ridges. Rasterise individually sloping facets rather than a sine
## wave. Cyclic coordinate sampling keeps both ends of every strip seamless.
func _mountains() -> Texture2D:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var crests: Array[Vector2] = []
	for i in 19:
		crests.append(Vector2(i * W / 19.0 + _rng.randf_range(-18,18), _rng.randf_range(44, 112)))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.082
	noise.seed = 82
	for x in W:
		var angle := TAU * x / W
		var n := noise.get_noise_2d(164.0 * cos(angle), 164.0 * sin(angle))
		var top := H
		var shade := 0.0
		for crest in crests:
			var dx := wrapf(x - crest.x, -W * 0.5, W * 0.5)
			var ht := crest.y - absf(dx) * (0.51 if dx < 0 else 0.77) + n * 8.0 - 25.0 * (0.5 - cos(angle * 4.0) * 0.5)
			if H - roundi(ht) < top:
				top = H - roundi(ht)
				shade = 0.54 if dx < -n * 5.0 else 0.26
		var snow := maxi(0, roundi(57.0 - top + n * 15.0))
		for y in range(top, H):
			var f := noise.get_noise_2d(float(x) - (y - top) * 0.49, y * 0.24)
			var v := shade + floorf(f * 4.0) * 0.092
			if y - top < snow and f > -0.1:
				v += 0.20 if shade > 0.4 else 0.08
			if y == top:
				v = 0.91 if shade > 0.4 else 0.62
			img.set_pixel(x, y, Color(clampf(v, 0, 1), 0, 0))
	return ImageTexture.create_from_image(img)


## Crumbling arcologies still linked by a few slack relay cables. Broken pylons
## share the same visual language as the three displaced pieces of the moon.
func _ruins() -> Texture2D:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var dark := Color(0.19, 0, 0)
	var lit := Color(0.69, 0, 0)
	var wire := Color(0.41, 0, 0, 0.72)
	# The old freight line runs east above a second band of distant buildings.
	for x in range(0, W, 2):
		var a := TAU * x / W
		var h := int(46 + 9 * sin(6 * a) + 5 * cos(5 * a) + 4 * sin(a * 13.0))
		var top := H - h - _rng.randi_range(1, 8)
		if _rng.randf() < 0.055:
			top -= _rng.randi_range(10, 27)
		_bar(img, x, top, _rng.randi_range(2, 5), H, Color(0.43,0,0))
		if _rng.randf() < 0.50:
			_bar(img, x, top + _rng.randi_range(1,4), 1, 1, Color(0.34, _rng.randf_range(0.20,0.8),0))
		if x % 22 == 0:
			_bar(img, x, 88, 3, 53, Color(0.15,0,0))
			_bar(img, x+1, 88, 1, 40, Color(0.54,0,0))
		_bar(img, x, 87, 3, 3, Color(0.2,0,0))
		if _rng.randf() < 0.15:
			_bar(img, x, 87, 1, 1, Color(0.88,0.68,0))
	for anchor in [82, 368, 545, 891]:
		var start := Vector2i(anchor - 49, _rng.randi_range(48, 73))
		var end := Vector2i(anchor + 8, _rng.randi_range(16, 49))
		var start_y := start.y
		var end_y := end.y
		for j in 58:
			var t := j / 57.0
			var y := lerpf(start_y, end_y, t) + t * (1.0 - t) * 53
			_bar(img, start.x + j, roundi(y), 1, 1, wire)
			if j < 28:
				_bar(img, start.x + j, roundi(y + t * t * 48.0 + 3), 1, 2, wire)
		# Spires and broken retaining walls along the base.
		for j in 28:
			var off := _rng.randi_range(-74, 74)
			var hh := _rng.randi_range(17, 65) - int(absf(off) / 5.0)
			var ww := _rng.randi_range(2, 10)
			var x: int = anchor + off
			_bar(img, x, H-hh, ww, hh, Color(_rng.randf_range(0.20, 0.44), 0, 0))
			_bar(img, x, H-hh, 1, hh, lit)
			if j % 4 == 0:
				_bar(img, x, H-hh-6, 1, 6, dark)
		for tip in [start, end]:
			var w := 7 if tip == start else 15
			var left: int = tip.x - w / 2
			var y: int = tip.y
			_bar(img, tip.x - 1, y-11, 1, 14, wire)
			_bar(img, tip.x - 1, y-11, 1, 1, Color(0.8, 1, 0))
			_bar(img, left+2, y-2, w-6, H, dark)
			_bar(img, left+2, y-4, 2, H, lit)
			_bar(img, left, y+8, w, H, dark)
			_bar(img, left, y+8, 2, H, lit)
			_bar(img, left+2, y+8, int(w * 0.32), H, Color(0.54, 0, 0))
			_bar(img, left-3, y+14, w+6, 3, dark)
			_bar(img, left-3, y+14, w+2, 1, lit)
			_bar(img, left + w-2, y + 6, 1, 43, Color(0.36, 0, 0))
			for j in range(y + 20, H-24, 6):
				_bar(img, left+1, j, w-3, 1, Color(0.34, 0, 0))
				for k in range(2, w-1, 4):
					if _rng.randf() < 0.34:
						_bar(img, left+k, j, 2, 1, Color(0.5, _rng.randf_range(0.27, 0.91), 0))
			if w > 12:
				_bar(img, left+6, y+19, 2, 20, Color(0.06, 0, 0))
				_bar(img, left+6, y+19, 1, 14, Color(0.4, 0.76, 0))
				# A snapped aqueduct, supports partly buried in the scree.
				for j in 62:
					var x: int = tip.x + j
					var h := 6 + int(pow(absf(float(j % 20) - 10.0) / 10.0, 4.0) * 22.0)
					if j > 40 and j < 45:
						continue
					_bar(img, x, y + 42, 1, h, dark)
					_bar(img, x, y + 42, 1, 1, lit)
					if j % 20 < 2:
						_bar(img, x, y + 42, 1, 80, Color(0.26, 0, 0))
	# A belt of rolling foothills merging the towers into their surroundings.
	for x in W:
		var a := TAU * x / W
		var ht := roundi(41 + 14 * cos(a * 4) + 6 * cos(a * 11 + 1) + 3 * sin(a * 23))
		var y := H - ht + _rng.randi_range(-2, 2)
		_bar(img, x, y, 1, H, Color(0.28, 0, 0))
		_bar(img, x, y, 1, _rng.randi_range(1, 6), Color(0.45, 0, 0))
		if _rng.randf() < 0.20:
			_pine(img, x, y + 2, _rng.randi_range(4, 14), 0.16)
	return ImageTexture.create_from_image(img)


func _pine(img: Image, x: int, y: int, height: int, base: float) -> void:
	_bar(img, x, y-height, 1, height, Color(base, 0, 0))
	for j in range(2, height-1):
		var spread := (0.38 + 0.11 * (j % 5)) * j * 0.32
		var w := maxi(1, roundi(spread + _rng.randf_range(-0.9, 0.9)))
		_bar(img, x-w, y-height+j, 2*w, 1, Color(base, 0, 0))
		if j % 4 != 0:
			_bar(img, x-w, y-height+j, 1 + int(w * 0.6), 1, Color(base + 0.15, 0, 0))


func _grove(arid: bool) -> Texture2D:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for x in W:
		var a := TAU * x / W
		var ht := roundi(22 + 9 * cos(a * 7) + 5 * cos(a * 13 + 2) + 3 * sin(a * 24))
		var y := H - ht + _rng.randi_range(-2, 2)
		if arid:
			y += roundi(3 * sin(38 * a))
			if x % 14 == 0 and _rng.randf() < 0.46:
				var h := _rng.randi_range(9, 38)
				for j in 7:
					var offset := _rng.randi_range(-11, 11)
					var top := y - h + int(absf(offset) * 1.1)
					_bar(img, x+offset, top, _rng.randi_range(2, 8), H, Color(0.38,0,0))
					_bar(img, x+offset, top, 2, H, Color(0.72,0,0))
		else:
			if x % 6 == 0:
				_pine(img, x, y + 8, _rng.randi_range(10, 48), 0.19)
			if x % 4 == 0:
				_pine(img, x, y + 6, _rng.randi_range(9, 24), 0.12)
		_bar(img, x, y, 1, H, Color(0.08, 0, 0))
		_bar(img, x, y, 1, 3, Color(0.19, 0, 0))
	return ImageTexture.create_from_image(img)
