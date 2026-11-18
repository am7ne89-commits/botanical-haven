extends Node3D
## The halo on the floor while a pot is carried (Plant Synergy): a soft
## disc the size of the synergy reach, coloured by the bonus the plant would
## get there (grey when none), with the bonus names floating above it.
## Made by UrbanLife, which feeds it the drag controller's moves.

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(0.86, 0.95, r) * (1.0 - smoothstep(0.95, 1.0, r));
	float fill = (1.0 - smoothstep(0.0, 0.95, r)) * 0.18;
	float pulse = 0.8 + 0.2 * sin(TIME * 3.0);
	ALBEDO = tint.rgb;
	ALPHA = (ring * 0.8 + fill) * tint.a * pulse;
}
"""

var _disc: MeshInstance3D
var _material: ShaderMaterial
var _label: Label3D


func _ready() -> void:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * Synergy.RADIUS * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	_disc = MeshInstance3D.new()
	_disc.mesh = quad
	_disc.material_override = _material
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position.y = 0.02
	add_child(_disc)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 34
	_label.outline_size = 10
	_label.pixel_size = 0.004
	_label.position.y = 1.35
	add_child(_label)
	visible = false


## Shows the halo for `plant` at `at` (or hides it with null).
func follow(plant: Node3D, plants: Array) -> void:
	if plant == null or not is_instance_valid(plant):
		visible = false
		return
	var at := plant.global_position
	global_position = Vector3(at.x, 0.0, at.z)
	var links := Synergy.bonuses(plant, at, plants)
	var names := []
	# Sunlight Grid: the exposure here, and whether the species likes it.
	var item := Catalog.by_scene(plant.scene_file_path)
	var here := Exposure.zone(Exposure.light_at(plant.get_tree(), at))
	var wanted := str(item.get("needs", {}).get("light", "half"))
	if here == wanted:
		names.append("☀ " + TranslationServer.translate("Exposition idéale") + " : " + Exposure.label(here))
	else:
		names.append(Exposure.label(here) + " (" + TranslationServer.translate("préfère") + " " + Exposure.label(wanted) + ")")
	var color := Color(0.85, 0.85, 0.85, 0.55)
	for id in links:
		names.append("✦ " + Synergy.label(id))
		if names.size() == 2:
			color = Synergy.RULES[id].color
			color.a = 1.0
	_material.set_shader_parameter("tint", color)
	_label.text = "\n".join(names)
	_label.modulate = color.lightened(0.2)
	visible = true
