## Lighting.gd
## Day/night ambient + dynamic 2D lights.
##
##   • A CanvasModulate darkens the whole world. Its target is a blend of
##     time-of-day brightness AND how deep the player is below the surface
##     (caves stay dark even at noon).
##   • The player carries a soft PointLight2D that brightens in the dark.
##   • Emissive placeable blocks (torch/furnace/alchemy) spawn a PointLight2D
##     when placed and remove it when broken.
##   • The sky ColorRect is tinted to match the cycle.

class_name Lighting
extends Node2D

const DAY_DURATION  := 180.0   # seconds for a full day+night
const CAVE_DEPTH    := 40.0    # blocks below surface for full darkness

const COL_DAY        := Color(1.00, 0.98, 0.92)
const COL_NIGHT      := Color(0.36, 0.39, 0.52)   # playable moonlit night
const COL_CAVE       := Color(0.34, 0.35, 0.46)   # cool, moody, faintly navigable
const COL_UNDERWORLD := Color(0.82, 0.40, 0.22)   # hot lava-lit glow deep down (not a black void)
const SKY_DAY    := Color("#4a7fc0")
const SKY_NIGHT  := Color("#0a0a1e")

var _player    : Player
var _generator : WorldGenerator
var _sky        # Sky

var _modulate     : CanvasModulate
var _player_light : PointLight2D
var _sun          : DirectionalLight2D
var _light_tex    : Texture2D
var _torch_lights : Dictionary = {}   # Vector2i → PointLight2D
var _env          : Environment       # post-processing: bloom + colour grading


func setup(player: Player, gen: WorldGenerator, sky) -> void:
	_player    = player
	_generator = gen
	_sky       = sky


func _ready() -> void:
	_light_tex = _make_light_tex()

	_modulate = CanvasModulate.new()
	_modulate.color = COL_DAY
	add_child(_modulate)

	_player_light = PointLight2D.new()
	_player_light.texture       = _light_tex
	_player_light.color         = Color(1.0, 0.93, 0.78)
	_player_light.energy        = 0.0
	_player_light.texture_scale = 5.2   # wide carry-light so caves are navigable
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
	env.glow_bloom         = 0.12
	env.glow_blend_mode    = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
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

	Events.block_placed.connect(_on_block_placed)
	Events.block_broken.connect(_on_block_broken)


func _process(_dt: float) -> void:
	if _player == null or _generator == null:
		return

	# ── Time of day (0 = dawn, 0.5 = noon-ish, 1 = dawn again) ──────────────────
	var t := fmod(Progression.play_time / DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)   # 0 at midnight, 1 at midday

	# ── Depth below surface ─────────────────────────────────────────────────────
	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var below := pby - _generator.get_surface_row(pbx)
	var cave := clampf(float(below) / CAVE_DEPTH, 0.0, 1.0)

	# ── Ambient colour ──────────────────────────────────────────────────────────
	var surface_col := COL_NIGHT.lerp(COL_DAY, day_light)
	var ambient := surface_col.lerp(COL_CAVE, cave)
	# Deep underworld glows faintly red instead of going pitch black.
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
	var deep := clampf(float(pby - underworld_row) / 24.0, 0.0, 1.0)
	_modulate.color = ambient.lerp(COL_UNDERWORLD, deep)

	# ── Sky ─────────────────────────────────────────────────────────────────────
	if _sky:
		_sky.update_visual(day_light, cave, t)

	# ── Player carry-light: bright when dark or deep ────────────────────────────
	# Floor near 0 so the daylight surface isn't washed out by an additive glow;
	# ramps up only as it actually gets dark/deep (keeps caves navigable).
	var darkness := maxf(1.0 - day_light, cave)
	_player_light.energy = lerpf(0.04, 2.0, darkness * darkness)

	# ── Sun: directional light that shades the normal-mapped tiles ───────────────
	if _sun:
		_sun.energy = clampf(day_light - 0.18, 0.0, 1.0) * (1.0 - cave) * 0.45
		# Arc from upper-left at dawn to upper-right at dusk
		_sun.rotation = lerpf(-0.7, 0.7, t)
		# Warmer hue near dawn/dusk, neutral at noon
		_sun.color = Color(1.0, 0.7, 0.45).lerp(Color(1.0, 0.97, 0.88), clampf(day_light, 0, 1))

	# ── Depth-driven grade: punchier + moodier the deeper you descend ────────────
	if _env:
		_env.adjustment_contrast   = lerpf(1.08, 1.20, cave)
		_env.adjustment_saturation = lerpf(1.05, 1.0, cave) + deep * 0.10
		_env.glow_intensity        = lerpf(0.85, 1.15, maxf(cave, 1.0 - day_light))


# ── Dynamic block lights ──────────────────────────────────────────────────────

func _on_block_placed(world_pos: Vector2i, block_id: int) -> void:
	if not Blocks.is_emissive(block_id):
		return
	if _torch_lights.has(world_pos):
		return
	var light := PointLight2D.new()
	light.texture       = _light_tex
	light.color         = Blocks.get_color(block_id).lerp(Color(1, 0.85, 0.5), 0.4)
	light.energy        = 1.2
	light.texture_scale = 1.3
	light.blend_mode    = Light2D.BLEND_MODE_ADD
	light.global_position = Vector2(
		world_pos.x * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5,
		world_pos.y * Blocks.BLOCK_SIZE + Blocks.BLOCK_SIZE * 0.5)
	add_child(light)
	_torch_lights[world_pos] = light


func _on_block_broken(world_pos: Vector2i, _block_id: int) -> void:
	if _torch_lights.has(world_pos):
		_torch_lights[world_pos].queue_free()
		_torch_lights.erase(world_pos)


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
