## Sky.gd
## A screen-space dynamic sky: vertical gradient that shifts with the day/night
## cycle, a sun/moon disc arcing overhead, twinkling stars at night, and slow
## drifting clouds. Driven by Lighting.update_visual().

class_name SkyView
extends CanvasLayer

const STAR_COUNT := 110
const CLOUD_COUNT := 6

const DAY_TOP    := Color("#3f86d6")
const DAY_BOT    := Color("#bfe0ff")
const NIGHT_TOP  := Color("#070718")
const NIGHT_BOT  := Color("#1a1d3a")

var _bg     : TextureRect
var _grad   : Gradient
var _gtex   : GradientTexture2D
var _painter : Control

var _day_light : float = 1.0
var _cave      : float = 0.0
var _t         : float = 0.25
var _cloud_x   : float = 0.0
# --- ADDED: weather --- eases 0→1 while it rains; greys the sky + dims the sun.
var _rain      : float = 0.0
var _raining   : bool  = false
var _corrupt   : bool  = false   # Lua Corrompida → recolours the moon blood-red
# --- ADDED: biome weather --- eases 0→1 while a biome storm rages; tints the sky a
# dusty tan (sandstorm) or a pale whiteout (blizzard). Driven by Events.biome_weather_changed.
var _biome_wx  : String = ""
var _bwx       : float  = 0.0
# --- ADDED: aurora --- shimmering polar curtains on clear snow-biome nights. Driven by
# Lighting (which knows the player's biome/depth) via set_aurora(); eased here.
var _aurora    : float  = 0.0
var _aurora_t  : float  = 0.0

var _stars  : Array = []   # [Vector2 uv, phase]
var _clouds : Array = []   # [uv, scale, speed]


func _ready() -> void:
	layer = -10

	_grad = Gradient.new()
	_grad.set_color(0, DAY_TOP)
	_grad.set_color(1, DAY_BOT)
	_gtex = GradientTexture2D.new()
	_gtex.gradient = _grad
	_gtex.fill_from = Vector2(0, 0)
	_gtex.fill_to   = Vector2(0, 1)
	_gtex.width  = 8
	_gtex.height = 256

	_bg = TextureRect.new()
	_bg.texture = _gtex
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_bg)

	_painter = Control.new()
	_painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painter.draw.connect(_draw_sky)
	add_child(_painter)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in range(STAR_COUNT):
		_stars.append([Vector2(rng.randf(), rng.randf() * 0.7), rng.randf() * TAU])
	for i in range(CLOUD_COUNT):
		_clouds.append([Vector2(rng.randf(), rng.randf() * 0.4 + 0.05),
						rng.randf() * 0.6 + 0.7, rng.randf() * 0.4 + 0.3])
	Events.weather_changed.connect(func(r: bool): _raining = r)
	Events.corrupt_moon_changed.connect(func(a: bool): _corrupt = a)
	Events.biome_weather_changed.connect(func(k: String): _biome_wx = k)


func update_visual(day_light: float, cave: float, t: float) -> void:
	_day_light = day_light
	_cave = cave
	_t = t
	# Gradient colours blend day↔night, then darken underground
	var top := NIGHT_TOP.lerp(DAY_TOP, day_light).lerp(Color(0.055, 0.043, 0.072), cave * 0.9)
	var bot := NIGHT_BOT.lerp(DAY_BOT, day_light).lerp(Color(0.055, 0.043, 0.072), cave * 0.9)
	# Overcast: grey the sky while it rains (surface only).
	var overcast := Color(0.34, 0.37, 0.44)
	top = top.lerp(overcast, _rain * 0.62 * (1.0 - cave))
	bot = bot.lerp(overcast.lightened(0.08), _rain * 0.52 * (1.0 - cave))
	# Biome weather: wash the sky toward a dusty tan (sandstorm) or pale whiteout
	# (blizzard) while a storm rages (surface only). Eased via _bwx.
	var bwx_col : Color = Color(0.78, 0.82, 0.90) if _biome_wx == "blizzard" else Color(0.74, 0.62, 0.40)
	top = top.lerp(bwx_col, _bwx * 0.60 * (1.0 - cave))
	bot = bot.lerp(bwx_col.lightened(0.10), _bwx * 0.55 * (1.0 - cave))
	_grad.set_color(0, top)
	_grad.set_color(1, bot)
	_painter.queue_redraw()


func _process(dt: float) -> void:
	_cloud_x = fmod(_cloud_x + dt * 0.01, 1.0)
	_rain = move_toward(_rain, 1.0 if _raining else 0.0, dt * 0.4)
	_bwx = move_toward(_bwx, 1.0 if _biome_wx != "" else 0.0, dt * 0.5)
	_aurora = move_toward(_aurora, _aurora_t, dt * 0.5)


## Lighting drives this each frame (it knows the player's biome + depth): 1 = full aurora.
func set_aurora(v: float) -> void:
	_aurora_t = clampf(v, 0.0, 1.0)


func _draw_sky() -> void:
	var size := _painter.size
	if size.x <= 0:
		return
	var sky_vis := 1.0 - _cave    # everything fades as we go underground

	# ── Parallax mountains (anchored to the world horizon, scroll with camera) ──
	if sky_vis > 0.05:
		var cam := get_viewport().get_camera_2d()
		var cam_x := 0.0
		var horizon := size.y * 0.5
		if cam:
			cam_x = cam.global_position.x
			# Where the surface sits on screen, so mountains rise out of the horizon
			# instead of floating at a fixed screen position.
			var surf_y := 80.0 * 16.0   # SURFACE_ROW * BLOCK_SIZE
			horizon = (surf_y - cam.global_position.y) * cam.zoom.y + size.y * 0.5
		# far → near: higher up, lower contrast & slower scroll for distance.
		_mountain_layer(size, cam_x, sky_vis, 0.04, horizon - size.y * 0.10, size.y * 0.085, 0.0040, 0.0,
			Color("#26344a"), Color("#7ba0c6"))
		_mountain_layer(size, cam_x, sky_vis, 0.10, horizon - size.y * 0.04, size.y * 0.100, 0.0060, 2.1,
			Color("#172234"), Color("#557aa0"))
		_mountain_layer(size, cam_x, sky_vis, 0.19, horizon + size.y * 0.02, size.y * 0.120, 0.0090, 4.7,
			Color("#0e1626"), Color("#3a5d7e"))
		# Nearer hazy treeline hugging the horizon → woodland depth behind the play
		# surface (rounded crowns, faster parallax than the hills).
		_treeline_layer(size, cam_x, sky_vis, 0.26, horizon + size.y * 0.015, size.y * 0.075, 0.020,
			Color("#15241a"), Color("#33563b"))

	# ── Stars (night) ──────────────────────────────────────────────────────────
	var star_a := clampf((1.0 - _day_light) * sky_vis, 0.0, 1.0)
	if star_a > 0.02:
		for s in _stars:
			var uv: Vector2 = s[0]
			var twinkle: float = 0.6 + 0.4 * sin(_t * 40.0 + s[1])
			_painter.draw_circle(Vector2(uv.x * size.x, uv.y * size.y),
				1.3, Color(1, 1, 1, star_a * twinkle))

	# ── Aurora (clear snow-biome nights) ──────────────────────────────────────────
	if _aurora > 0.02 and sky_vis > 0.2:
		_draw_aurora(size)

	# ── Dawn / dusk horizon glow ──────────────────────────────────────────────────
	# A warm band hugging the horizon when the sun is low (sunrise / sunset),
	# giving the sky depth instead of a flat top-to-bottom gradient.
	var twilight := clampf(1.0 - abs(_day_light - 0.5) * 2.6, 0.0, 1.0)  # peaks at low sun
	twilight *= clampf(_day_light * 4.0, 0.0, 1.0) * sky_vis             # gone at full night
	if twilight > 0.03:
		var arc_xx := _t * size.x
		var arc_yy := size.y * (0.62 - 0.5 * sin(_t * PI))
		var warm := Color(1.0, 0.55, 0.30, twilight * 0.42)
		# Concentric horizon-hugging glow centred under the low sun.
		for ring in range(4):
			var rr := (4 - ring) * 90.0
			var aa := warm
			aa.a = warm.a * (0.30 + 0.18 * ring)
			_painter.draw_circle(Vector2(arc_xx, arc_yy + size.y * 0.10), rr, aa)

	# ── Sun / Moon arc ───────────────────────────────────────────────────────────
	# Day peaks at t≈0.5. Sun travels left→right across the day.
	var arc_x := _t * size.x
	var arc_y := size.y * (0.62 - 0.5 * sin(_t * PI))   # high at noon
	if _day_light > 0.25 and sky_vis > 0.1:
		var sa := clampf((_day_light - 0.25) * 1.6, 0, 1) * sky_vis * (1.0 - _rain * 0.85)
		_god_rays(Vector2(arc_x, arc_y), size, sa)
		# Warmer disc when low (dawn/dusk), bright white-gold at noon.
		var core := Color(1.0, 0.74, 0.42).lerp(Color(1.0, 0.98, 0.85), _day_light)
		# Soft layered halo so the sun blooms instead of being a flat disc.
		_painter.draw_circle(Vector2(arc_x, arc_y), 64, Color(core.r, core.g, core.b, sa * 0.10))
		_painter.draw_circle(Vector2(arc_x, arc_y), 44, Color(core.r, core.g, core.b, sa * 0.18))
		_painter.draw_circle(Vector2(arc_x, arc_y), 27, Color(1.0, 0.93, 0.62, sa))
		# HDR-bright core (>1.0) so the bloom post-process catches it.
		_painter.draw_circle(Vector2(arc_x, arc_y), 19, Color(1.6, 1.5, 1.2, sa))
	else:
		# Moon on the opposite side of the arc, with a cool halo + craters.
		var mx := fmod(_t + 0.5, 1.0) * size.x
		var my := size.y * (0.62 - 0.5 * sin(fmod(_t + 0.5, 1.0) * PI))
		var ma := clampf((0.5 - _day_light) * 1.6, 0, 1) * sky_vis
		# Lua Corrompida recolours the moon an ominous blood-red (HDR core blooms).
		var halo := Color(1.0, 0.33, 0.30) if _corrupt else Color(0.7, 0.78, 1.0)
		var mid  := Color(1.2, 0.36, 0.34) if _corrupt else Color(0.78, 0.84, 1.0)
		var disc := Color(1.5, 0.42, 0.38) if _corrupt else Color(0.92, 0.95, 1.05)
		var crat := Color(0.7, 0.16, 0.18) if _corrupt else Color(0.78, 0.82, 0.95)
		var halo_r := 48.0 if _corrupt else 40.0
		_painter.draw_circle(Vector2(mx, my), halo_r, Color(halo.r, halo.g, halo.b, ma * 0.12))
		_painter.draw_circle(Vector2(mx, my), 27, Color(mid.r, mid.g, mid.b, ma * 0.20))
		_painter.draw_circle(Vector2(mx, my), 18, Color(disc.r, disc.g, disc.b, ma))
		# Faint craters for character.
		_painter.draw_circle(Vector2(mx + 5, my - 3), 3.5, Color(crat.r, crat.g, crat.b, ma * 0.7))
		_painter.draw_circle(Vector2(mx - 4, my + 5), 2.5, Color(crat.r, crat.g, crat.b, ma * 0.7))
		_painter.draw_circle(Vector2(mx + 2, my + 6), 2.0, Color(crat.r, crat.g, crat.b, ma * 0.6))

	# ── Clouds ───────────────────────────────────────────────────────────────────
	var cloud_a := clampf(_day_light * 0.6 * sky_vis, 0, 1)
	if cloud_a > 0.03:
		for c in _clouds:
			var uv: Vector2 = c[0]
			var sc: float = c[1]
			var spd: float = c[2]
			var cx := fmod(uv.x + _cloud_x * spd, 1.0) * size.x
			var cy := uv.y * size.y
			_draw_cloud(Vector2(cx, cy), sc, Color(1, 1, 1, cloud_a))


## One rolling silhouette layer. Height is a continuous function of world-x so
## it scrolls seamlessly (no wrap seams) as the camera moves.
## Shimmering polar curtains: three wavy vertical ribbons of green/teal/violet light in
## the upper sky, built from stacked convex quads (triangulation-safe) with a vertical
## alpha fade + a sine shimmer animated by `_t`. Strength scaled by `_aurora`.
func _draw_aurora(size: Vector2) -> void:
	var top_y := size.y * 0.05
	var bot_y := size.y * 0.40
	var palette := [Color(0.32, 1.0, 0.56), Color(0.30, 0.90, 0.96), Color(0.62, 0.50, 1.0)]
	var steps := 10
	for b in range(3):
		var col: Color = palette[b]
		var bx := size.x * (0.20 + 0.30 * float(b))
		var bw := size.x * 0.12
		var drift := sin(_t * 0.5 + float(b)) * bw * 0.5
		for i in range(steps):
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			var y0 := lerpf(top_y, bot_y, t0)
			var y1 := lerpf(top_y, bot_y, t1)
			var w0 := bx + sin(t0 * 5.0 + _t * 1.0 + float(b) * 1.7) * bw + drift
			var w1 := bx + sin(t1 * 5.0 + _t * 1.0 + float(b) * 1.7) * bw + drift
			var h0 := bw * (0.55 - t0 * 0.30) * (0.7 + 0.3 * sin(t0 * 12.0 + _t * 4.0 + float(b)))
			var h1 := bw * (0.55 - t1 * 0.30) * (0.7 + 0.3 * sin(t1 * 12.0 + _t * 4.0 + float(b)))
			var a0 := maxf(0.0, _aurora * 0.42 * (1.0 - t0) * (0.6 + 0.4 * sin(t0 * 10.0 + _t * 3.0 + float(b))))
			var a1 := maxf(0.0, _aurora * 0.42 * (1.0 - t1) * (0.6 + 0.4 * sin(t1 * 10.0 + _t * 3.0 + float(b))))
			var quad := PackedVector2Array([
				Vector2(w0 - h0, y0), Vector2(w0 + h0, y0),
				Vector2(w1 + h1, y1), Vector2(w1 - h1, y1)])
			var cols := PackedColorArray([
				Color(col.r, col.g, col.b, a0), Color(col.r, col.g, col.b, a0),
				Color(col.r, col.g, col.b, a1), Color(col.r, col.g, col.b, a1)])
			_painter.draw_polygon(quad, cols)


func _mountain_layer(size: Vector2, cam_x: float, sky_vis: float, factor: float,
		base_y: float, amp: float, freq: float, phase: float,
		night_col: Color, day_col: Color) -> void:
	if base_y > size.y:
		return   # horizon is below the screen (deep underground) → nothing to draw
	var col := night_col.lerp(day_col, _day_light)
	col.a = sky_vis
	var n := 56
	var top := PackedVector2Array()
	for i in range(n + 1):
		var sx := size.x * float(i) / n
		var wx := (sx + cam_x * factor) * freq + phase
		var hgt := sin(wx) * 0.6 + sin(wx * 2.3 + 1.7) * 0.28 + sin(wx * 0.5 + 0.4) * 0.5
		# Clamp to the screen bottom (the part below is hidden behind terrain anyway).
		top.append(Vector2(sx, minf(base_y - hgt * amp, size.y)))
	_fill_silhouette(top, size.y, col)


## A nearer hazy treeline: rounded crowns (stacked abs(sin) humps) filled down to
## the screen bottom, mostly hidden behind the foreground terrain so only the
## crowns poke above the horizon — a distant-forest depth cue.
func _treeline_layer(size: Vector2, cam_x: float, sky_vis: float, factor: float,
		base_y: float, amp: float, freq: float, night_col: Color, day_col: Color) -> void:
	if base_y > size.y:
		return
	var col := night_col.lerp(day_col, _day_light)
	col.a = sky_vis
	var n := 92
	var top := PackedVector2Array()
	for i in range(n + 1):
		var sx := size.x * float(i) / n
		var wx := (sx + cam_x * factor) * freq
		var hgt := absf(sin(wx)) * 0.7 + absf(sin(wx * 2.7 + 1.3)) * 0.3
		# Clamp to the screen bottom (the part below is hidden behind terrain anyway).
		top.append(Vector2(sx, minf(base_y - hgt * amp, size.y)))
	_fill_silhouette(top, size.y, col)


## Fills a silhouette profile down to `floor_y` as a strip of convex trapezoid quads.
## Convex quads can't self-intersect, so the triangulator never fails — the older
## single-polygon form occasionally choked ("Invalid polygon data") on collinear /
## degenerate profiles near the horizon. Fully-on-floor columns are skipped (hidden
## behind terrain anyway), which also avoids degenerate zero-height quads.
func _fill_silhouette(top: PackedVector2Array, floor_y: float, col: Color) -> void:
	for i in range(top.size() - 1):
		var a: Vector2 = top[i]
		var b: Vector2 = top[i + 1]
		if a.y >= floor_y - 0.5 and b.y >= floor_y - 0.5:
			continue
		_painter.draw_colored_polygon(PackedVector2Array([
			a, b, Vector2(b.x, floor_y), Vector2(a.x, floor_y)]), col)


func top_bg_color(_a: float) -> Color:
	# The night-sky colour at the moon's height, used to "cut" the crescent.
	return NIGHT_TOP.lerp(DAY_TOP, _day_light)


## Volumetric sun shafts: soft warm beams fanning down from the sun, animated for a
## gentle shimmer. Subtle (low alpha) so it reads as cinematic light, not haze.
func _god_rays(sun: Vector2, size: Vector2, intensity: float) -> void:
	if intensity <= 0.02:
		return
	var warm := Color(1.0, 0.96, 0.78)
	var t := Time.get_ticks_msec() * 0.001
	var n := 7
	for i in range(n):
		var ang := lerpf(0.62, PI - 0.62, float(i) / float(n - 1)) + 0.06 * sin(t * 0.5 + float(i))
		var dir := Vector2(cos(ang), sin(ang))
		var far := sun + dir * size.y * 1.5
		var beam_w := 13.0 + 6.0 * sin(t * 0.8 + float(i) * 1.7)
		var col := warm
		col.a = intensity * (0.035 + 0.025 * (0.5 + 0.5 * sin(t * 0.7 + float(i) * 1.3)))
		# A thick line, not a tapered quad: a long thin trapezoid trips the polygon
		# triangulator ("Invalid polygon data, triangulation failed") on sliver phases.
		# A line never triangulates and at this alpha the taper loss is invisible.
		_painter.draw_line(sun, far, col, beam_w)


func _draw_cloud(pos: Vector2, sc: float, col: Color) -> void:
	_painter.draw_circle(pos, 14 * sc, col)
	_painter.draw_circle(pos + Vector2(16 * sc, 4 * sc), 11 * sc, col)
	_painter.draw_circle(pos + Vector2(-15 * sc, 5 * sc), 10 * sc, col)
	_painter.draw_circle(pos + Vector2(4 * sc, 8 * sc), 13 * sc, col)
