// Animated liquid shader for the dedicated liquid TileMap (water + lava).
// Waves are keyed to WORLD position so they stay continuous ACROSS tile borders
// (no per-cell reset), which is what kills the "stack of static squares" look when
// a column of liquid falls. Alpha comes from the tile texture (water is
// translucent ~0.5, lava near-opaque ~0.95), so one shader serves both.
shader_type canvas_item;
render_mode blend_mix;

uniform float wave_amp   = 0.9;    // vertical wobble, in tile pixels
uniform float wave_freq  = 0.13;   // spatial frequency (per world pixel)
uniform float wave_speed = 2.3;    // ripple time speed
uniform float flow_speed = 1.6;    // downward scroll so falling streams read as moving
uniform float caustic    = 0.20;   // brightness shimmer strength
uniform float edge_soft  = 0.10;   // feather the top/bottom of each cell so stacks blend

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME;

	// Two summed sines at different scales = organic, non-repeating wobble.
	float wob = sin(world_pos.x * wave_freq + t * wave_speed)
	          + 0.5 * sin(world_pos.x * wave_freq * 2.3 - t * wave_speed * 1.7);

	vec2 uv = UV;
	uv.y += wob * wave_amp * TEXTURE_PIXEL_SIZE.y;   // wobble only vertically (atlas is a horizontal strip → no neighbour bleed)

	vec4 col = texture(TEXTURE, uv);

	// Caustic shimmer: a moving interference pattern; the world_pos.y term scrolls
	// downward over time so a vertical falling stream visibly flows.
	float c = sin(world_pos.x * wave_freq * 1.7 + t * wave_speed)
	        * cos(world_pos.y * wave_freq * 1.5 - t * flow_speed);
	col.rgb += col.rgb * c * caustic;

	COLOR = col * COLOR;
}
