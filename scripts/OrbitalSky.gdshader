// Core-9. Each atlas channel is a paint mask, not sRGB colour data.
// All palettes below are art-directed in display space. Convert once for HDR 2D.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D satellite : filter_nearest, repeat_disable;
uniform sampler2D cirrus : filter_nearest, repeat_enable;
uniform sampler2D alpine : filter_nearest, repeat_enable;
uniform sampler2D citadel : filter_nearest, repeat_enable;
uniform sampler2D conifers : filter_nearest, repeat_enable;
uniform sampler2D mesa : filter_nearest, repeat_enable;
uniform sampler2D starlight : filter_nearest, repeat_enable;
uniform bool linear_output = true;
uniform bool cinematic = true;
uniform vec2 resolution;
uniform vec2 moon_center;
uniform float moon_radius;
uniform float horizon;
uniform float camera_x;
uniform float clock;
uniform float daylight;
uniform vec2 sun_uv;
uniform float storm;
uniform float snowstorm;
uniform float dust;
uniform float aurora;
uniform float corruption;
uniform float cave;
uniform float desert;
uniform vec4 biome_tint;
uniform vec4 forest_color;
const vec3 deep = vec3(0.045, 0.05, 0.114);

vec3 output_color(vec3 c) {
	c = max(c, vec3(0.0));
	if (linear_output) {
		return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	}
	return c;
}

// A layer in a 1024 × 144 strip. Clamp Y so no terrain wraps into space.
vec2 strip(vec2 px, float x_scroll, float baseline, float scale) {
	return (floor(vec2(px.x / scale + x_scroll, clamp((px.y - baseline) / scale + 144.0, 0.0, 143.0))) + 0.5) / vec2(1024.0, 144.0);
}

vec3 lit_cloud(vec2 px, float scroll, float y, float scale, vec3 sky, vec3 shadow, vec3 highlight, float weight) {
	vec4 mask = texture(cirrus, strip(px, scroll, y, scale));
	vec3 body = mix(shadow, highlight, mask.r);
	return mix(sky, body, mask.a * weight);
}

vec3 ringworld(vec2 px, vec3 sky, float day, float twilight, float visibility) {
	vec2 local = (px - moon_center) / moon_radius;
	float radius = length(local);
	float halo = max(0.0, 1.0 - abs(radius - 0.84) * 0.92);
	vec3 radiation = mix(vec3(0.21, 0.82, 1.00), vec3(1.0, 0.42, 0.12), max(corruption, twilight));
	sky += radiation * (halo * halo * (0.20 - 0.13 * day)) * visibility;
	vec2 uv = local * vec2(48.0 / 248.0, 48.0 / 152.0) + 0.5;
	vec4 body = texture(satellite, uv);
	vec3 crust = mix(vec3(0.074, 0.097, 0.265), vec3(0.215, 0.441, 0.658), day);
	vec3 ice = mix(vec3(0.49, 0.86, 1.0), vec3(0.91, 0.969, 1.0), day);
	ice = mix(ice, vec3(1.02, 0.29, 0.097), twilight);
	crust = mix(crust, vec3(0.069, 0.082, 0.18), twilight);
	vec3 plate = mix(crust, ice, mix(body.r, body.r * body.r, twilight * 0.76));
	plate = mix(plate, vec3(0.28,0.03,0.08) + body.r * vec3(0.87,0.30,0.12), corruption);
	float hot = body.g * (0.94 + 0.06 * sin(clock * 1.7));
	plate = mix(plate, radiation * 1.20 + vec3(0.23), hot);
	vec3 dust_ring = mix(vec3(1.0, 0.87, 0.72), vec3(0.49, 0.93, 1.0), body.r);
	dust_ring = mix(dust_ring, vec3(1.0, 0.76, 0.32), twilight);
	plate = mix(plate, dust_ring + vec3(0.10), body.b);
	return mix(sky, plate, body.a * visibility * (1.0 - 0.43 * day * (1.0 - twilight) - 0.09 * twilight));
}

vec3 polar_lights(vec2 px, float strength) {
	float t = clock * 0.22;
	float wave = sin(px.x * 0.023 + t) + 0.40 * sin(px.x * 0.049 - t * 1.1);
	float edge = 63.0 + 12.0 * wave + 17.0 * cos(px.x * 0.009 - t);
	float curtain = 0.68 + 0.15 * sin(0.46 * px.x + t * 3.0) + 0.17 * cos(0.19 * px.x - t * 3.0);
	float height = 0.008 * (edge - px.y);
	vec3 emission = mix(vec3(0.16, 1.0, 0.78), vec3(0.38, 0.25, 0.95), clamp(height * 2.7,0.0,1.0));
	float fade = max(0.0, 1.0 - abs(height * (height > 0.0 ? 1.7 : 22.0)));
	return emission * curtain * fade * fade * strength * 0.47;
}

vec3 panorama(vec2 px) {
	float day = smoothstep(0.19, 0.86, daylight);
	float twilight = 1.0 - smoothstep(0.075, 0.333, abs(daylight - 0.535));
	float weather = max(max(storm, dust), snowstorm);
	float visibility = 1.0 - 0.91 * weather;

	vec3 top = mix(vec3(0.04, 0.065, 0.20), vec3(0.13, 0.45, 0.78), day);
	vec3 middle = mix(vec3(0.19, 0.23, 0.45), vec3(0.38, 0.77, 0.92), day);
	vec3 glow = mix(vec3(0.31, 0.63, 0.75), vec3(0.98, 0.94, 0.80), day);
	top = mix(top, vec3(0.058, 0.132, 0.241), twilight);
	middle = mix(middle, vec3(0.84, 0.19, 0.156), twilight);
	glow = mix(glow, vec3(1.0, 0.47, 0.16), twilight);
	top = mix(top, biome_tint.rgb, biome_tint.a * 0.48);
	middle = mix(middle, biome_tint.rgb, biome_tint.a);
	glow = mix(glow, biome_tint.rgb, biome_tint.a * 0.4);
	glow = mix(glow, vec3(0.94, 0.23, 0.25), corruption * 0.64);

	float sky_y = px.y / max(horizon - 19.0, 110.0);
	// Restrained value stepping preserves the pixel grid in the gradient.
	float v = floor(sky_y * 168.0) / 168.0;
	vec3 sky = mix(top, middle, smoothstep(0.03, 0.64, v));
	sky = mix(sky, glow, smoothstep(0.44, 0.82, v));
	vec4 star = texture(starlight, (px + vec2(floor(camera_x * 0.008), 0.0)) / vec2(768.0,320.0));
	float twinkle = 0.78 + 0.22 * sin(clock * 1.95 + star.g * 34.4);
	float density = (1.0 - smoothstep(0.13,0.71,daylight)) * (1.0 - smoothstep(0.1,0.78,v));
	sky += mix(vec3(1.0,0.85,0.74), vec3(0.75,0.92,1.0), star.b) * star.r * twinkle * density * visibility;
	if (aurora > 0.01 && cinematic) {
		sky += polar_lights(px, aurora * visibility);
	}

	// The sun crosses from left to right. Until sunrise the planet is the main light.
	vec2 sun = resolution * sun_uv;
	vec2 rel = px - floor(sun);
	float r = length(rel);
	float shine = smoothstep(0.21, 0.54, daylight) * visibility;
	float corona = max(0.0, 1.0 - r / 103.0);
	vec3 solar = mix(vec3(1.0, 0.97, 0.83), vec3(1.0, 0.77, 0.34), twilight);
	sky += solar * shine * (corona * corona * 0.32 + 0.072 * step(r, 20.0) + 0.03 * step(r, 27.0));
	sky = mix(sky, solar * 1.15, step(r,14.5) * shine);
	sky = ringworld(px, sky, day, twilight, visibility);
	float clear_air = 0.38 + 0.62 * smoothstep(0.8, 1.22, length(px - moon_center) / moon_radius);

	// High wisps and low cumulus travel at different speeds relative to the ground.
	vec3 shadow = mix(middle * 0.83, vec3(0.41, 0.26, 0.43), twilight * 0.94);
	vec3 tips = mix(glow, vec3(1.0, 0.99, 0.92), day * 0.86);
	tips = mix(tips, vec3(1.0,0.59,0.29), twilight);
	if (cinematic) {
		sky = lit_cloud(px, camera_x * 0.023 - clock * 1.52, horizon * 0.35 + 37.0, 0.81,
				sky, shadow * 0.88, tips, (0.44 + 0.37 * twilight + 0.15 * weather) * clear_air);
	}
	sky = lit_cloud(px, camera_x * 0.037 - clock * 2.33 + 415.0, horizon - 8.0, 1.19,
			sky, shadow, tips, 0.79 * clear_air);
	if (cinematic) {
		sky = lit_cloud(px, camera_x * 0.041 - clock * 3.67 + 209.0, horizon - 39.0, 1.11,
				sky, shadow * 0.91, tips, 0.78 * clear_air);
	}
	sky = mix(sky, vec3(0.25, 0.32, 0.44) + glow * 0.22, storm * 0.57);
	vec3 haze = mix(glow, middle, 0.49);
	haze = mix(haze, vec3(0.77, 0.245, 0.245), twilight * 0.78);

	// Distant fractured ranges, near peaks, ruins, then the valley's treeline.
	vec4 far = texture(alpine, strip(px, camera_x * 0.054 + 443.0, horizon - 33.0, 0.76));
	vec3 stone = mix(vec3(0.16, 0.23, 0.42), vec3(0.30, 0.55, 0.75), day);
	stone = mix(stone, vec3(0.205, 0.17, 0.375), twilight);
	stone = mix(stone, biome_tint.rgb, biome_tint.a * 0.62);
	vec3 range_color = mix(stone, haze, 0.30 + 0.46 * far.r);
	sky = mix(sky, range_color, far.a);
	vec4 near = texture(alpine, strip(px, camera_x * 0.099, horizon + 7.0, 0.94));
	vec3 peaks = mix(stone * 0.90, haze, near.r * 0.72);
	peaks = mix(peaks, haze, smoothstep(0.67,1.12,sky_y) * 0.47);
	sky = mix(sky, peaks, near.a);

	vec4 tower = texture(citadel, strip(px, camera_x * 0.151, horizon + 24.0, 0.90));
	vec3 base = mix(vec3(0.047, 0.107, 0.22), vec3(0.113, 0.295, 0.431), day);
	base = mix(base, biome_tint.rgb, biome_tint.a * 0.38);
	vec3 city = mix(base, stone, tower.r * 1.14);
	float beacon = 0.78 + 0.22 * sin(clock * 2.55);
	city = mix(city, vec3(1.19, 0.73, 0.41), tower.g * beacon * (1.0 - day * 0.30));
	city = mix(city, mix(haze, vec3(0.205,0.313,0.46), twilight), smoothstep(0.67, 1.13, sky_y) * 0.47);
	sky = mix(sky, city, tower.a);
	vec2 uv = strip(px, camera_x * 0.31, horizon + 22.0, 1.15);
	vec4 trees = mix(texture(conifers, uv), texture(mesa, uv), desert);
	vec3 wood = mix(vec3(0.032,0.087,0.168), forest_color.rgb, 0.19 + day * 0.81);
	wood = mix(wood, stone, 0.09 + trees.r * 0.76);
	wood = mix(wood, mix(glow, vec3(0.23,0.41,0.58), twilight), smoothstep(0.86, 1.17, sky_y) * 0.23);
	sky = mix(sky, wood, trees.a);
	sky = mix(sky, vec3(0.92,0.77,0.51), dust * 0.54);
	sky = mix(sky, vec3(0.69,0.84,0.93), snowstorm * 0.61);
	return sky;
}

void fragment() {
	vec2 px = floor(UV * resolution) + 0.5;
	vec3 color = deep;
	if (cave < 0.999) {
		color = mix(panorama(px), deep, cave);
	}
	COLOR = vec4(output_color(color), 1.0);
}
