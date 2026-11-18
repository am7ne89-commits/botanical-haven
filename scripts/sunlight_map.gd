extends MeshInstance3D
## Sunlight Grid: the room's light as a discreet chequer on the floor, shown
## only while placing (carrying an object, or in decorate mode): golden near
## the windows (plein soleil), soft green in the middle (mi-ombre), lavender
## in the dim corners (ombre). The same light the plants feel
## (RoomBuilder.window_light_at, Exposure.zone). Made by UrbanLife.

const MAX_WINDOWS := 24
const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 windows[24];
uniform int window_count = 0;
uniform bool bright = false;
uniform vec2 origin;
uniform float fade = 1.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float light = 0.4;
	if (bright) { light = 1.0; }
	for (int i = 0; i < window_count; i++) {
		float d = length(world.xz - windows[i].xy);
		light = max(light, clamp(1.15 - d / 6.0, 0.4, 1.0));
	}
	vec3 sun = vec3(1.0, 0.82, 0.35);
	vec3 half_shade = vec3(0.55, 0.85, 0.5);
	vec3 shade = vec3(0.6, 0.55, 0.95);
	vec3 col = light >= 0.8 ? sun : (light >= 0.55 ? half_shade : shade);
	vec2 cell = fract((world.xz - origin) / 0.5);
	float line = 1.0 - smoothstep(0.0, 0.06, min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y)));
	ALBEDO = col;
	ALPHA = (0.16 + line * 0.25) * fade;
}
"""

var _material: ShaderMaterial


func _ready() -> void:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Fits the room and its windows.
func fit(builder: Node) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(builder.width, builder.depth)
	mesh = plane
	global_position = Vector3(builder.x_min + builder.width * 0.5, 0.015, builder.z_min + builder.depth * 0.5)
	var list := []
	for window in builder.windows:
		if list.size() >= MAX_WINDOWS:
			break
		list.append(Vector4(window.center.x, window.center.z, 0, 0))
	while list.size() < MAX_WINDOWS:
		list.append(Vector4.ZERO)
	_material.set_shader_parameter("windows", list)
	_material.set_shader_parameter("window_count", mini(builder.windows.size(), MAX_WINDOWS))
	_material.set_shader_parameter("bright", builder.is_bright_everywhere())
	_material.set_shader_parameter("origin", Vector2(builder.x_min, builder.z_min))
