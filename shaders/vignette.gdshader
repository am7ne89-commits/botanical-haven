shader_type canvas_item;
// Final lens touch, multiplied over the whole picture: a soft vignette that
// draws the eye to the room in the middle, and a very fine film grain.
render_mode blend_mul;

uniform float vignette = 0.28;
uniform float softness = 0.75;
uniform float grain = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x * 0.6;
	float v = 1.0 - smoothstep(0.32, 0.32 + softness, length(uv) * 1.6) * vignette;
	float n = (hash(SCREEN_UV * 1000.0 + fract(TIME) * 37.0) - 0.5) * grain;
	COLOR = vec4(vec3(v + n), 1.0);
}
