// Gentle wind-sway for foliage tiles (tree canopies). Each leaf tile is nudged
// horizontally by a world-position + time sine, so the whole canopy ripples like
// wind and stays continuous across tile borders. Amplitude is intentionally small
// so neighbouring leaf tiles move near-together and don't tear open gaps.
shader_type canvas_item;

uniform float sway_amp   = 1.4;    // max horizontal displacement, in pixels
uniform float sway_speed = 1.1;    // time speed
uniform float sway_freq  = 0.05;   // low spatial frequency → neighbours sway together

void vertex() {
	vec2 wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float phase = wpos.x * sway_freq + wpos.y * 0.015 + TIME * sway_speed;
	float s = sin(phase) + 0.35 * sin(phase * 2.3 + 1.7);
	VERTEX.x += s * sway_amp;
}
