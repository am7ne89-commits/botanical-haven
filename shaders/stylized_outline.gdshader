// A subtle ink outline for characters and creatures (gl_compatibility):
// the back faces, pushed out along the normals, drawn in a dark warm tone.
// Used as the next pass of shaders/stylized_pbr.gdshader.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, blend_mix;

uniform vec4 outline_color : source_color = vec4(0.22, 0.13, 0.1, 1.0);
uniform float thickness : hint_range(0.0, 0.02) = 0.003;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
