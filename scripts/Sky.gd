## One unlit pass for the sky. All parallax layers follow the smoothed camera.
class_name SkyView
extends CanvasLayer

const ART := preload("res://scripts/OrbitalArt.gd")
const SHADER := preload("res://scripts/OrbitalSky.gdshader")

# Keep the satellite above the gap between the guide’s house and the canopy.
const FOCUS := Vector2(0.46, 0.208)

# RGB = local atmosphere, A = how far to lean away from the solar palette.
const CLIMATES := [
	Color(0.55, 0.81, 0.94, 0.025), # plains
	Color(0.95, 0.55, 0.29, 0.37),  # desert
	Color(0.16, 0.58, 0.77, 0.065), # forest
	Color(0.65, 0.86, 0.99, 0.23),  # snow
	Color(0.09, 0.72, 0.61, 0.21),  # jungle
	Color(0.74, 0.15, 0.45, 0.54),  # corruption
	Color(0.43, 0.29, 0.95, 0.44),  # alien
]
const GROVES := [
	Color("#245565"), Color("#784344"), Color("#215263"), Color("#456583"),
	Color("#13555a"), Color("#583559"), Color("#35436f"),
]

var _sky := ShaderMaterial.new()
var _clock := 0.0
var _day := 0.55
var _t := 0.26
var _depth := 0.0
var _cave := 0.0
var _raining := false
var _rain := 0.0
var _corrupt := false
var _corruption := 0.0
var _biome_wx := ""
var _dust := 0.0
var _snow := 0.0
var _aurora := 0.0
var _aurora_t := 0.0
var _biome := 0
var _color: Color = CLIMATES[0]
var _grove: Color = GROVES[0]
var _arid := 0.0
var _terrain_y := 0.0
var _target_y := 0.0
var _in_game := false
var _canvas: ColorRect


func _ready() -> void:
	layer = -10
	_sky.shader = SHADER
	var textures: Dictionary = ART.new().textures()
	for key in textures:
		_sky.set_shader_parameter(key, textures[key])
	_canvas = ColorRect.new()
	_canvas.material = _sky
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_sky.set_shader_parameter("linear_output", get_viewport().use_hdr_2d and RenderingServer.get_current_rendering_method() != "gl_compatibility")
	_quality(Settings.graphics_quality)
	Settings.graphics_quality_changed.connect(_quality)
	Events.weather_changed.connect(func(r: bool): _raining = r)
	Events.corrupt_moon_changed.connect(func(a: bool): _corrupt = a)
	Events.biome_weather_changed.connect(func(k: String): _biome_wx = k)
	_process(0.0)


func _quality(tier: String) -> void:
	_sky.set_shader_parameter("cinematic", tier != "low")


## Keep foreground shafts and background disc locked to the same celestial arc.
static func sun_uv(orbit: float, daylight: float) -> Vector2:
	var twilight := 1.0 - smoothstep(0.075, 0.333, absf(daylight - 0.535))
	return Vector2(orbit, 0.66 - 0.607 * sin(orbit * PI) + 0.13 * twilight)


func update_visual(day_light: float, cave: float, t: float) -> void:
	_day = day_light
	_depth = cave
	_t = t


func set_aurora(v: float) -> void:
	_aurora_t = clampf(v, 0.0, 1.0)


## Use the local terrain, not the world's nominal surface. The latter can be
## several hundred pixels above or below the play surface at the same time.
func set_landscape(biome: int, surface_y: float) -> void:
	_biome = clampi(biome, 0, CLIMATES.size() - 1)
	_target_y = surface_y
	if not _in_game:
		_in_game = true
		_terrain_y = _target_y
		_color = CLIMATES[_biome]
		_grove = GROVES[_biome]
		_arid = 1.0 if _biome == WorldGenerator.BIOME_DESERT else 0.0
		_cave = _depth


func _process(dt: float) -> void:
	_clock += dt
	_rain = move_toward(_rain, 1.0 if _raining else 0.0, dt * 0.40)
	_dust = move_toward(_dust, 1.0 if _biome_wx == "sandstorm" else 0.0, dt * 0.50)
	_snow = move_toward(_snow, 1.0 if _biome_wx == "blizzard" else 0.0, dt * 0.50)
	_corruption = move_toward(_corruption, 1.0 if _corrupt else 0.0, dt * 0.48)
	_aurora = move_toward(_aurora, _aurora_t, dt * 0.50)
	_arid = move_toward(_arid, 1.0 if _biome == WorldGenerator.BIOME_DESERT else 0.0, dt * 0.63)
	_cave = move_toward(_cave, _depth, dt * 1.75)
	var blend := 1.0 - exp(-dt * 1.47)
	_color = _color.lerp(CLIMATES[_biome], blend)
	_grove = _grove.lerp(GROVES[_biome], blend)
	_terrain_y = lerpf(_terrain_y, _target_y, blend)
	# The painted sky vanishes below the surface, with no background spilling
	# through distant caves. While deep, even the texture fetches can be skipped.
	_sky.set_shader_parameter("cave", smoothstep(0.015, 0.47, _cave))
	if _cave >= 0.47:
		return

	var size := _canvas.size
	if size.y < 1.0 or size.x < 1.0:
		return
	var res := size * (360.0 / size.y)
	var cam_x := 0.0
	var horizon := res.y * 0.542
	var center := res * FOCUS
	var cam := get_viewport().get_camera_2d() if _in_game else null
	if cam:
		var pos := cam.get_screen_center_position()
		cam_x = pos.x - WorldGenerator.WORLD_WIDTH * Blocks.BLOCK_SIZE * 0.5
		var delta_y := (_terrain_y - pos.y) * cam.zoom.y * 360.0 / size.y
		horizon += clampf(delta_y * 0.60, -65.0, 180.0)
		# The broken moon has much smaller apparent motion than the far peaks.
		center.x -= sin(cam_x * 0.000079) * 30.0
		center.y += clampf(delta_y * 0.06, -8.0, 24.0)
	_sky.set_shader_parameter("resolution", res)
	_sky.set_shader_parameter("moon_center", center.round())
	_sky.set_shader_parameter("moon_radius", 49.0)
	_sky.set_shader_parameter("horizon", roundf(horizon))
	_sky.set_shader_parameter("camera_x", cam_x)
	_sky.set_shader_parameter("clock", _clock)
	_sky.set_shader_parameter("daylight", _day)
	_sky.set_shader_parameter("sun_uv", sun_uv(_t, _day))
	_sky.set_shader_parameter("storm", _rain)
	_sky.set_shader_parameter("snowstorm", _snow)
	_sky.set_shader_parameter("dust", _dust)
	_sky.set_shader_parameter("aurora", _aurora)
	_sky.set_shader_parameter("corruption", _corruption)
	_sky.set_shader_parameter("desert", _arid)
	_sky.set_shader_parameter("biome_tint", Vector4(_color.r, _color.g, _color.b, _color.a))
	_sky.set_shader_parameter("forest_color", Vector4(_grove.r, _grove.g, _grove.b, _grove.a))
