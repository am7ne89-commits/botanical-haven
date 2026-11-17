shader_type canvas_item;
// Tilt-shift "miniature diorama" look: a sharp band across the middle of the
// screen, gently blurring towards the top and bottom, with a touch of extra
// colour so the room reads like a little model.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float focus_center = 0.46;
uniform float focus_width = 0.2;
uniform float strength = 2.2;
uniform float saturation = 1.06;

void fragment() {
	float d = abs(SCREEN_UV.y - focus_center);
	float t = smoothstep(focus_width, focus_width + 0.38, d);
	float lod = t * strength;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + lod * 2.0);
	vec3 c = textureLod(screen_texture, SCREEN_UV, lod).rgb * 0.36;
	c += textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), lod).rgb * 0.16;
	c += textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), lod).rgb * 0.16;
	c += textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), lod).rgb * 0.16;
	c += textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), lod).rgb * 0.16;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(grey), c, saturation);
	COLOR = vec4(c, 1.0);
}
