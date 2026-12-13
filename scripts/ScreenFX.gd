## ScreenFX.gd
## Full-screen post-process layer (CanvasLayer) with three shader passes:
##   • Distortion — heat-haze near lava/underworld + underwater wobble/tint
##     (samples the screen via hint_screen_texture).
##   • God rays   — additive light shafts from the sun on the surface by day.
##   • Volumetric fog — animated noise fog whose density rises with depth/night.
## Uniform strengths are driven each frame by the player's state.

class_name ScreenFX
extends CanvasLayer

var _player
var _generator : WorldGenerator
var _chunk_manager

var _distort_mat : ShaderMaterial
var _ray_mat     : ShaderMaterial
var _fog_mat     : ShaderMaterial
var _distort_rect : ColorRect
var _ray_rect     : ColorRect
var _fog_rect     : ColorRect
var _time        : float = 0.0

var _heat := 0.0
var _water := 0.0
var _rays := 0.0
var _fog := 0.0
# --- ADDED: weather --- a surface "overcast" dim that fades in while it rains.
var _rain_dim : ColorRect
var _raining  : bool = false
var _rain     : float = 0.0
# --- ADDED: weather --- a brief bright flash on a lightning strike, decays fast.
var _flash_rect : ColorRect
var _flash      : float = 0.0
# --- ADDED: biome weather --- a full-screen colour wash that eases in while a biome
# storm rages: warm sandy haze for a sandstorm, a pale-white whiteout for a blizzard.
# Surface-only, like the rain dim. The two independent fades preserve storm colour.
var _bwx_rect : ColorRect
var _biome_wx : String = ""
var _snow_mix : float = 0.0
var _dust_mix : float = 0.0

const DISTORT_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float heat = 0.0;
uniform float water = 0.0;
uniform float time = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	float h = sin(uv.y * 42.0 + time * 3.0) + sin(uv.x * 31.0 - time * 2.2);
	float w = sin(uv.y * 18.0 + time * 1.6) + cos(uv.x * 14.0 + time * 1.2);
	uv.x += h * 0.0035 * heat + w * 0.006 * water;
	uv.y += cos(uv.x * 26.0 + time * 2.5) * 0.0035 * heat;
	vec4 col = texture(screen_tex, uv);
	col.rgb = mix(col.rgb, col.rgb * vec3(1.18, 0.96, 0.85), heat * 0.6);
	col.rgb = mix(col.rgb, col.rgb * vec3(0.45, 0.7, 1.15) + vec3(0.0,0.04,0.10), water * 0.6);
	COLOR = col;
}
"""

const RAY_CODE := """
shader_type canvas_item;
render_mode blend_add;
uniform float strength = 0.0;
uniform vec2 sun_uv = vec2(0.5, 0.1);
uniform float time = 0.0;
void fragment() {
	vec2 d = SCREEN_UV - sun_uv;
	float dist = length(d);
	float ang = atan(d.y, d.x);
	float rays = 0.78 + 0.22 * sin(ang * 13.0 + time * 0.4);
	float falloff = 1.0 - smoothstep(0.0, 0.95, dist);
	float a = rays * falloff * falloff * strength * 0.13;
	COLOR = vec4(vec3(1.0, 0.95, 0.78) * a, a);
}
"""

const FOG_CODE := """
shader_type canvas_item;
uniform float density = 0.0;
uniform float time = 0.0;
uniform vec3 fog_color : source_color = vec3(0.5, 0.55, 0.7);
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	float a = hash(i), b = hash(i + vec2(1,0)), c = hash(i + vec2(0,1)), d = hash(i + vec2(1,1));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a,b,u.x), mix(c,d,u.x), u.y);
}
void fragment() {
	vec2 uv = SCREEN_UV * vec2(4.0, 3.0);
	float n = noise(uv + vec2(time * 0.05, 0.0)) * 0.6 + noise(uv * 2.1 - vec2(time * 0.03, 0.0)) * 0.4;
	float a = clamp(n * density, 0.0, 1.0) * 0.55;
	COLOR = vec4(fog_color, a);
}
"""


func setup(player, gen: WorldGenerator, cm) -> void:
	_player = player
	_generator = gen
	_chunk_manager = cm


func _ready() -> void:
	layer = 5
	_distort_rect = _make_rect(DISTORT_CODE); _distort_mat = _distort_rect.material as ShaderMaterial
	_fog_rect     = _make_rect(FOG_CODE);     _fog_mat     = _fog_rect.material as ShaderMaterial
	_ray_rect     = _make_rect(RAY_CODE);     _ray_mat     = _ray_rect.material as ShaderMaterial
	# Fog + god-rays are the heavy passes — disabled on Low/Medium. Distort is cheap
	# and always on. Re-apply live when the player changes graphics quality.
	_apply_shader_quality()
	Settings.graphics_quality_changed.connect(func(_q): _apply_shader_quality())
	# Overcast dim — a plain dark-blue rect (no shader) whose alpha fades in while it
	# rains on the surface. Added last so it sits above the other passes.
	_rain_dim = ColorRect.new()
	_rain_dim.color = Color(0.10, 0.13, 0.22, 0.0)
	_rain_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rain_dim)
	Events.weather_changed.connect(func(r: bool): _raining = r)
	# Lightning flash — a bright white-blue rect on top, alpha spiked by the strike.
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(0.85, 0.90, 1.0, 0.0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)
	Events.lightning.connect(func(): _flash = 1.0)
	# Biome-weather wash — a plain coloured rect (no shader) above the overcast dim whose
	# colour and alpha follow the individual storm intensities.
	_bwx_rect = ColorRect.new()
	_bwx_rect.color = Color(0.80, 0.68, 0.42, 0.0)
	_bwx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bwx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bwx_rect)
	Events.biome_weather_changed.connect(func(k: String): _biome_wx = k)


func _apply_shader_quality() -> void:
	var heavy : bool = bool(Settings.quality_params().get("heavy_shaders", true))
	# Fog density is hardcoded to 0 (the underground haze was removed), so the fog
	# pass only ever draws a fully-transparent full-screen rect — keep it hidden on
	# every tier to skip that wasted draw instead of showing it on heavy.
	if _fog_rect:
		_fog_rect.visible = false
	if _ray_rect:
		_ray_rect.visible = heavy


func _make_rect(code: String) -> ColorRect:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var r := ColorRect.new()
	r.material = mat
	r.color = Color(1, 1, 1, 1)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _process(dt: float) -> void:
	if _player == null or _chunk_manager == null or _generator == null:
		return
	_time += dt

	var pbx := floori(_player.global_position.x / Blocks.BLOCK_SIZE)
	var pby := floori(_player.global_position.y / Blocks.BLOCK_SIZE)
	var surf := _generator.get_surface_row(pbx)
	var below := pby - surf
	var cave := clampf(float(below) / 40.0, 0.0, 1.0)
	var t := fmod(Progression.play_time / Lighting.DAY_DURATION, 1.0)
	var day_light := 0.5 - 0.5 * cos(t * TAU)

	# State detection
	var submerged: bool = _chunk_manager.get_block(pbx, pby) == Blocks.WATER
	var near_lava := false
	if cave > 0.0:   # lava only exists underground — skip the 25-cell scan on the surface
		for dy in range(-2, 3):
			if near_lava:
				break   # one lava cell is enough — stop scanning the rest
			for dx in range(-2, 3):
				if _chunk_manager.get_block(pbx + dx, pby + dy) == Blocks.LAVA:
					near_lava = true
					break
	var underworld := below > int(WorldGenerator.WORLD_HEIGHT * 0.82) - surf

	# Targets, smoothed
	var heat_t := clampf((1.0 if near_lava else 0.0) + (0.6 if underworld else 0.0), 0.0, 1.0)
	var water_t := 1.0 if submerged else 0.0
	var rays_t := clampf(day_light - 0.2, 0.0, 1.0) * (1.0 - cave) * (1.0 - _rain * 0.85)
	# Fog fully disabled: the underground haze read as an ugly grey murk and added nothing
	# (the user asked to remove it). Darkness is carried by DarknessOverlay, not fog.
	var fog_t := 0.0

	_heat  = move_toward(_heat, heat_t, dt * 2.0)
	_water = move_toward(_water, water_t, dt * 3.0)
	_rays  = move_toward(_rays, rays_t, dt * 1.5)
	_fog   = move_toward(_fog, fog_t, dt * 1.0)
	# Weather: ease the overcast in/out; the dim only reads on the surface (1 - cave).
	_rain  = move_toward(_rain, 1.0 if _raining else 0.0, dt * 0.4)
	_rain_dim.color = Color(0.10, 0.13, 0.22, _rain * 0.22 * (1.0 - cave))
	_flash = move_toward(_flash, 0.0, dt * 5.0)   # fast decay
	_flash_rect.color = Color(0.85, 0.90, 1.0, _flash * 0.55 * (1.0 - cave))
	# The skyline carries most of the storm tint. Preserve the character’s
	# silhouette and fade snow out as snow, without a sudden shift to ochre.
	_snow_mix = move_toward(_snow_mix, 1.0 if _biome_wx == "blizzard" else 0.0, dt * 0.7)
	_dust_mix = move_toward(_dust_mix, 1.0 if _biome_wx == "sandstorm" else 0.0, dt * 0.7)
	var snow := Color(0.90, 0.94, 1.0)
	var sand := Color(0.82, 0.66, 0.38)
	var shade := sand.lerp(snow, _snow_mix / maxf(0.001, _snow_mix + _dust_mix))
	shade.a = (0.22 * _snow_mix + 0.25 * _dust_mix) * (1.0 - cave)
	_bwx_rect.color = shade

	_distort_mat.set_shader_parameter("time", _time)
	_distort_mat.set_shader_parameter("heat", _heat)
	_distort_mat.set_shader_parameter("water", _water)

	# Skip uniform writes on hidden passes (god-rays off on Low/Medium; fog always
	# off) — a hidden CanvasItem renders nothing, so pushing params to it is wasted.
	if _ray_rect.visible:
		_ray_mat.set_shader_parameter("time", _time)
		_ray_mat.set_shader_parameter("strength", _rays)
		_ray_mat.set_shader_parameter("sun_uv", SkyView.sun_uv(t, day_light))

	if _fog_rect.visible:
		_fog_mat.set_shader_parameter("time", _time)
		_fog_mat.set_shader_parameter("density", _fog)
		# Fog tint: bluish at night, warm-grey underground
		_fog_mat.set_shader_parameter("fog_color",
			Vector3(0.45, 0.5, 0.7) if cave < 0.5 else Vector3(0.3, 0.28, 0.32))
