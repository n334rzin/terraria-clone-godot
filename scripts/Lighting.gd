## Lighting.gd
## Day/night ambient + dynamic 2D lights.
##
##   • A CanvasModulate darkens the whole world. Its target is a blend of
##     time-of-day brightness AND how deep the player is below the surface
##     (caves stay dark even at noon).
##   • The player carries a soft PointLight2D that brightens in the dark.
##   • Placed emissive blocks (torch/furnace/window…) are lit by ChunkManager,
##     which ties each light to the chunk lifecycle so none leak on unload.
##   • The sky ColorRect is tinted to match the cycle.

class_name Lighting
extends Node2D

const DAY_DURATION  := 420.0   # seconds for a full day+night (leisurely, not arcade-fast)
const CAVE_DEPTH    := 40.0    # blocks below surface for full darkness

const COL_DAY        := Color(1.00, 0.98, 0.92)
const COL_NIGHT      := Color(0.39, 0.45, 0.61)   # playable moonlit night
const COL_CAVE       := Color(0.34, 0.35, 0.46)   # cool, moody, faintly navigable
const COL_UNDERWORLD := Color(0.82, 0.40, 0.22)   # hot lava-lit glow deep down (not a black void)


var _player    : Player
var _generator : WorldGenerator
var _sky       : SkyView

var _raining := false
var _overcast := 0.0
var _modulate     : CanvasModulate
var _player_light : PointLight2D
var _sun          : DirectionalLight2D
var _light_tex    : Texture2D
var _env          : Environment       # post-processing: bloom + colour grading
var _glow_on   : bool  = true          # driven by Settings graphics quality
var _glow_base : float = 0.9           # tier's baseline glow intensity


func setup(player: Player, gen: WorldGenerator, sky: SkyView) -> void:
	_player    = player
	_generator = gen
	_sky       = sky


func _ready() -> void:
	_light_tex = _make_light_tex()
	Events.weather_changed.connect(func(wet: bool): _raining = wet)

	_modulate = CanvasModulate.new()
	_modulate.color = COL_DAY
	add_child(_modulate)

	_player_light = PointLight2D.new()
	_player_light.texture       = _light_tex
	_player_light.color         = Color(1.0, 0.93, 0.78)
	_player_light.energy        = 0.0
	_player_light.texture_scale = 1.36  # local pool of light, never a full-screen wash
	_player_light.blend_mode    = Light2D.BLEND_MODE_ADD   # brighten, don't replace
	if _player:
		_player.add_child(_player_light)

	# The sun: a directional 2D light that sculpts the normal-mapped tiles.
	# Only meaningful on the surface during daytime (energy driven below).
	_sun = DirectionalLight2D.new()
	_sun.color  = Color(1.0, 0.96, 0.86)
	_sun.energy = 0.0
	_sun.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_sun)

	# ── Post-processing: bloom + colour grading (the big one) ───────────────────
	# The world is full of HDR-bright content (sun core, lava, emissive ores, the
	# Aetherium, glowing eyes — all authored >1.0) that was never blooming because
	# the game viewport had NO WorldEnvironment (only the menu did). Turning glow on
	# makes all of it glow; the colour adjustments give the picture cinematic
	# contrast/saturation so it reads graded instead of flat-and-saturated.
	var env := Environment.new()
	env.background_mode    = Environment.BG_CANVAS
	env.glow_enabled       = true
	env.glow_intensity     = 0.9
	env.glow_strength      = 1.0
	env.glow_bloom         = 0.044
	env.glow_blend_mode    = Environment.GLOW_BLEND_MODE_SCREEN
	# Only genuinely HDR-bright sources (sun core, lava, boss FX, the carry-light core)
	# bloom — NOT ordinary torch-lit sprites. A low threshold made warm lamps blow nearby
	# NPC faces into white blobs ("claridade na cara"). 1.5 keeps the bloom for the truly
	# bright while leaving torch-lit characters clean.
	env.glow_hdr_threshold = 1.5
	env.glow_hdr_scale     = 2.0
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.6)
	env.adjustment_enabled    = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast   = 1.08
	env.adjustment_saturation = 1.05
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Glow is the single biggest GPU cost — drive it from the graphics-quality tier
	# (off on Low) and re-apply live when the player changes the setting.
	_apply_glow_quality()
	Settings.graphics_quality_changed.connect(func(_q): _apply_glow_quality())


func _apply_glow_quality() -> void:
	if _env == null:
		return
	var p := Settings.quality_params()
	_glow_on   = bool(p.get("glow", true))
	_glow_base = float(p.get("glow_intensity", 0.9))
	_env.glow_enabled = _glow_on
	if _glow_on:
		_env.glow_intensity = _glow_base


func _process(dt: float) -> void:
	if _player == null or _generator == null:
		return

	# ── Time of day (0 = midnight, 0.5 = noon) ──────────────────
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)   # 0 at midnight, 1 at midday

	# ── Depth below surface ─────────────────────────────────────────────────────
	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var surface := _generator.get_surface_row(pbx)
	var below := pby - surface
	var biome := _generator.biome_at(pbx)
	var cave := clampf(float(below) / CAVE_DEPTH, 0.0, 1.0)

	# ── Ambient colour ──────────────────────────────────────────────────────────
	# The DarknessOverlay now owns underground darkness (per-tile, revealed by torches),
	# so the global CanvasModulate only lightly cools the caves — otherwise the two
	# would stack into pitch black and even torch-lit pockets would read as near-black.
	_overcast = move_toward(_overcast, 1.0 if _raining else 0.0, dt * 0.40)
	var horizon_light := 1.0 - smoothstep(0.04, 0.29, absf(day_light - 0.53))
	var surface_col := COL_NIGHT.lerp(COL_DAY, day_light)
	surface_col = surface_col.lerp(Color(0.94, 0.73, 0.66), horizon_light * 0.54)
	surface_col = surface_col.lerp(Color(0.60, 0.70, 0.85), _overcast * day_light * 0.44)
	var ambient := surface_col.lerp(COL_CAVE, cave * 0.25)
	# Deep underworld glows faintly red instead of going pitch black.
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
	var deep := clampf(float(pby - underworld_row) / 24.0, 0.0, 1.0)
	_modulate.color = ambient.lerp(COL_UNDERWORLD, deep)
	_player.set_ambient_light(_modulate.color)

	# ── Sky ─────────────────────────────────────────────────────────────────────
	if _sky:
		_sky.update_visual(day_light, cave, t)
		_sky.set_landscape(biome, surface * Blocks.BLOCK_SIZE)
		# Aurora: shimmering polar curtains on clear snow-biome nights, surface only.
		# Lighting owns this gate because it's the node that knows biome + depth.
		var aur := 0.0
		if cave < 0.25 and day_light < 0.34 and biome == WorldGenerator.BIOME_SNOW:
			aur = clampf((0.34 - day_light) / 0.34, 0.0, 1.0) * (1.0 - clampf(cave * 4.0, 0.0, 1.0))
		_sky.set_aurora(aur)

	# ── Player carry-light: bright when dark or deep ────────────────────────────
	# Floor near 0 so the daylight surface isn't washed out by an additive glow;
	# ramps up only as it actually gets dark/deep (keeps caves navigable).
	var darkness := maxf(1.0 - day_light, cave)
	# Stronger, linear ramp so the carry-glow actually lights the pocket the
	# DarknessOverlay reveals around the player (dark rock needs real light to read).
	_player_light.energy = lerpf(0.04, 1.53, darkness * darkness) + cave * 0.34
	_player_light.color = Color(1.0, 0.83, 0.62).lerp(Color(0.76, 0.95, 1.0), cave)

	# ── Sun: directional light that shades the normal-mapped tiles ───────────────
	if _sun:
		_sun.energy = clampf(day_light - 0.18, 0.0, 1.0) * (1.0 - cave) * 0.37 * (1.0 - 0.78 * _overcast)
		# Arc from upper-left at dawn to upper-right at dusk
		_sun.rotation = lerpf(-0.7, 0.7, t)
		# Warmer hue near dawn/dusk, neutral at noon
		_sun.color = Color(1.0, 0.64, 0.41).lerp(Color(1.0, 0.97, 0.92), smoothstep(0.45, 0.95, day_light))

	# ── Depth-driven grade: punchier + moodier the deeper you descend ────────────
	if _env:
		_env.adjustment_contrast   = lerpf(1.045, 1.08, cave)
		_env.adjustment_saturation = lerpf(1.03, 1.0, cave) + deep * 0.10
		# Punchier glow in caves/at night, but scaled to the tier's base (skipped on Low).
		if _glow_on:
			_env.glow_intensity = lerpf(_glow_base, minf(_glow_base + 0.3, 1.3), maxf(cave, 1.0 - day_light))


# ── Light texture ─────────────────────────────────────────────────────────────

func _make_light_tex() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.55, Color(1, 1, 1, 0.5))
	var gt := GradientTexture2D.new()
	gt.gradient  = grad
	gt.fill      = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to   = Vector2(1.0, 0.5)
	gt.width     = 256
	gt.height    = 256
	return gt
