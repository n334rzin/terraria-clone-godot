## AmbientFX.gd
## Atmospheric particles that follow the player: fireflies drifting on the
## surface at night, and glowing embers rising deep underground. Emission is
## toggled by time-of-day and depth.

class_name AmbientFX
extends Node2D

var _player    : Player
var _generator : WorldGenerator
var _fireflies : CPUParticles2D
var _embers    : CPUParticles2D
var _motes      : CPUParticles2D   # drifting cave dust caught in the carry-light
var _pollen     : CPUParticles2D   # daytime surface pollen/spores drifting in the sun
var _rain       : CPUParticles2D   # surface rain streaks, toggled by the weather state
var _sand       : CPUParticles2D   # fast wind-blown tan grit, toggled by a sandstorm
var _snow       : CPUParticles2D   # heavy drifting snow, toggled by a blizzard
var _raining    : bool = false
var _biome_wx   : String = ""      # "" / "sandstorm" / "blizzard", cached from the signal
var _particle_scale : float = 1.0  # density multiplier from the graphics-quality tier
var _drift := 0.0


func setup(player: Player, gen: WorldGenerator) -> void:
	_player    = player
	_generator = gen


func _ready() -> void:
	_fireflies = _make_emitter(Color(1.44, 1.40, 0.54, 0.93), 18, Vector2(0, -6), 3.2, 0.86)
	_embers    = _make_emitter(Color(1.9, 0.71, 0.14, 0.91), 30, Vector2(0, -34), 3.0, 0.84)
	# Cave dust: pale, near-weightless flecks that drift slowly downward so caves
	# feel like they have air in them. Soft alpha so they only show in lit areas.
	_motes     = _make_emitter(Color(0.78, 0.84, 0.95, 0.35), 22, Vector2(0, 5), 5.0, 1.4)
	_motes.initial_velocity_min = 1.0
	_motes.initial_velocity_max = 7.0
	_motes.emission_rect_extents = Vector2(300, 190)
	# Daytime pollen: warm, near-weightless flecks drifting up in the sunlight so the
	# surface feels alive and sun-dappled rather than sterile.
	_pollen = _make_emitter(Color(1.0, 0.88, 0.57, 0.57), 20, Vector2(0, -3), 5.5, 0.94)
	_pollen.initial_velocity_min = 2.0
	_pollen.initial_velocity_max = 10.0
	_pollen.emission_rect_extents = Vector2(360, 150)
	# Rain: fast pale-blue streaks emitted from a wide band ABOVE the player so they
	# fall down across the view. Driven on/off by the weather state (surface only).
	_rain = _make_emitter(Color(0.72, 0.87, 1.0, 0.77), 200, Vector2(0, 1100), 1.0, 0.84)
	_rain.direction = Vector2(0.12, 1.0)   # a slight wind slant
	_rain.spread = 6.0
	_rain.initial_velocity_min = 280.0
	_rain.initial_velocity_max = 440.0
	_rain.texture = _droplet()
	# Sandstorm: dense, fast tan grit blown nearly horizontally across the view. Emitted
	# from a tall band to the LEFT of the player so it sweeps in on the wind. Short
	# lifetime + high velocity reads as stinging, low-visibility sand.
	_sand = _make_emitter(Color(0.95, 0.73, 0.37, 0.74), 340, Vector2(40, 26), 1.7, 1.43)
	_sand.direction = Vector2(1.0, 0.16)   # blown left→right with a slight downdraft
	_sand.spread = 14.0
	_sand.initial_velocity_min = 320.0
	_sand.initial_velocity_max = 560.0
	# Blizzard: heavy white snow drifting down with a strong wind slant. Slower and far
	# wider-spread than rain so it reads as fat, tumbling flakes, not streaks.
	_snow = _make_emitter(Color(0.97, 0.99, 1.0, 0.90), 300, Vector2(28, 120), 3.0, 0.67)
	_snow.direction = Vector2(0.5, 1.0)    # wind-driven diagonal fall
	_snow.spread = 28.0
	_snow.initial_velocity_min = 60.0
	_snow.initial_velocity_max = 150.0
	_snow.texture = _spark(true)
	_snow.angular_velocity_min = -90.0
	_snow.angular_velocity_max = 90.0
	var glint := _spark(false)
	_fireflies.texture = glint
	_embers.texture = glint
	_fireflies.tangential_accel_min = -10.0
	_fireflies.tangential_accel_max = 10.0
	_embers.direction = Vector2(-0.3, -1.0)
	_embers.spread = 42.0
	_fireflies.preprocess = 1.6
	_pollen.preprocess = 2.0
	# Precipitation appears behind solid tiles, roofs and the walls of shelters.
	# This also stops rain drawing through the soil while the player is above it.
	for particles: CPUParticles2D in [_rain, _snow, _sand, _pollen, _fireflies]:
		particles.z_as_relative = false
		particles.z_index = -55
		if particles != _pollen and particles != _fireflies:
			particles.preprocess = 0.15
		particles.light_mask = 0
	add_child(_fireflies)
	add_child(_embers)
	add_child(_motes)
	add_child(_pollen)
	add_child(_rain)
	add_child(_sand)
	add_child(_snow)
	_apply_particle_quality()
	Settings.graphics_quality_changed.connect(func(_q): _apply_particle_quality())
	Events.weather_changed.connect(func(r: bool): _raining = r)
	Events.biome_weather_changed.connect(func(k: String): _biome_wx = k)


## Scales emitter density by the graphics-quality tier (0 on Low → off in _process).
func _apply_particle_quality() -> void:
	_particle_scale = float(Settings.quality_params().get("particles", 1.0))
	if _particle_scale > 0.0:
		_fireflies.amount = maxi(1, int(round(18 * _particle_scale)))
		_embers.amount    = maxi(1, int(round(30 * _particle_scale)))
		_motes.amount     = maxi(1, int(round(22 * _particle_scale)))
		_pollen.amount    = maxi(1, int(round(20 * _particle_scale)))
		_rain.amount      = maxi(1, int(round(200 * _particle_scale)))
		_sand.amount      = maxi(1, int(round(340 * _particle_scale)))
		_snow.amount      = maxi(1, int(round(300 * _particle_scale)))


# A slanted, tapered 11-pixel stroke instead of a white square.
func _droplet() -> Texture2D:
	var img := Image.create(3, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		img.set_pixel(1 if y < 5 else 2, y, Color(1, 1, 1, 0.16 + y * 0.074))
	return ImageTexture.create_from_image(img)


func _spark(flake: bool) -> Texture2D:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var delta := Vector2(x - 4, y - 4)
			var a := (1.0 - smoothstep(0.0, 4.5, delta.length())) * 0.25
			if flake and (x == 4 or y == 4) and delta.length() <= 2.0:
				a = 0.85
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.set_pixel(4, 4, Color.WHITE)
	return ImageTexture.create_from_image(img)


func _fit_weather() -> void:
	var cam := get_viewport().get_camera_2d()
	if not cam:
		return
	# Emit from outside the current camera, including the view above the hero.
	var ext := get_viewport_rect().size / cam.zoom * 0.5
	var center := to_local(cam.get_screen_center_position())
	_rain.position = center - Vector2(27, ext.y + 30)
	_rain.emission_rect_extents = Vector2(ext.x + 110, 14)
	_snow.position = center - Vector2(98, ext.y + 34)
	_snow.emission_rect_extents = Vector2(ext.x + 208, 22)
	_sand.position = center - Vector2(ext.x + 18, 58)
	_sand.emission_rect_extents = Vector2(12, ext.y + 118)


func _make_emitter(col: Color, amount: int, gravity: Vector2, lifetime: float, scale: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount       = amount
	p.lifetime     = lifetime
	p.emitting     = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(360, 220)
	p.gravity      = gravity
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 18.0
	p.direction    = Vector2(0, -1)
	p.spread       = 180.0
	p.scale_amount_min = scale
	p.scale_amount_max = scale * 1.6
	p.color        = col
	p.local_coords = false
	# Taper both ends so no particle appears or disappears as a square flash.
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.13, 0.66, 1.0])
	ramp.colors = PackedColorArray([Color(1,1,1,0), Color.WHITE, Color.WHITE, Color(1,1,1,0)])
	p.color_ramp = ramp
	return p


func _process(dt: float) -> void:
	if _player == null or _generator == null:
		return
	# Low tier (scale 0): ambient particles fully off for performance.
	if _particle_scale <= 0.0:
		_fireflies.emitting = false
		_embers.emitting = false
		_motes.emitting = false
		_pollen.emitting = false
		_rain.emitting = false
		_sand.emitting = false
		_snow.emitting = false
		return
	var t := fmod(Progression.play_time / Lighting.DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)
	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var below := pby - _generator.get_surface_row(pbx)

	# Embers belong to the deep underworld, not ordinary caves (where they just
	# read as white static against the dark).
	var underworld_row := int(WorldGenerator.WORLD_HEIGHT * 0.82)
	var clear := not _raining and _biome_wx.is_empty()
	_drift += dt
	_fireflies.gravity = Vector2(5.0 * sin(_drift * 1.4), -5.0 + 3.0 * cos(_drift))
	_pollen.gravity = Vector2(5.5 + 4.0 * sin(_drift * 0.44), -2.0)
	_fireflies.emitting = clear and day_light < 0.35 and below < 6
	_pollen.emitting    = clear and day_light >= 0.45 and below < 6
	if not clear and below < 8:
		_fit_weather()
	_embers.emitting    = pby > underworld_row
	# Dust motes live in ordinary caves (below the surface but above the
	# underworld), where the carry-light catches them. Off on the surface and
	# in hell (embers own that space).
	_motes.emitting     = below > 8 and pby <= underworld_row
	# Rain only reads on/near the surface (it falls from the sky); off underground.
	_rain.emitting      = _raining and below < 8
	# Biome weather: a sandstorm (desert) or blizzard (snow) sweeps the surface. Like
	# rain these are sky events, so they're gated to on/near the surface. The state is
	# driven by WorldEvents via Events.biome_weather_changed (cached in _biome_wx).
	var on_surface := below < 8
	_sand.emitting      = on_surface and _biome_wx == "sandstorm"
	_snow.emitting      = on_surface and _biome_wx == "blizzard"
