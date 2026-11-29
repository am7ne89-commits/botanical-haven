extends Node3D
## Table placement synergies with visible energy links: two plants of
## complementary elements set side by side on the same display table
## (Lunar / Water next to Solar / Fire, under LINK_REACH apart, same height
## within 15 cm, both raised off the floor) are joined by a glowing arc of
## energy between their pots, flowing from moon-blue to sun-amber.
##   - both plants earn +30 % (value_factor(), PlantManager.income_of);
##   - every link feeds the Mother Tree SAP_PER_LINK sap every SAP_EVERY s.
## Each plant links to at most MAX_LINKS partners (nearest first). Rebuilt
## every 2 s, only when something moved. Added by RoomBuilder.

const LUNAR := ["glow_fern", "moon_lavender", "moon_flower", "star_fern", "crystal_rose", "floating_fern", "hero_lunar_fern",
	"boston_fern", "fern", "calathea", "glow_calathea", "pothos", "ivy", "monstera", "hero_monstera", "orchid", "string_of_hearts",
	"crystal_bellflower", "hanging_plant"]
const SOLAR := ["cactus", "mini_cactus", "star_cactus", "enchanted_citrus", "dwarf_olive", "sansevieria", "bonsai", "spark_bud",
	"neon_flytrap", "volatile_herb", "harp_flower", "palm", "bamboo", "flute_bamboo", "crystal_tree", "bush", "ficus_lyrata"]
const LINK_REACH := 1.1
const MAX_LINKS := 2
const VALUE := 1.3
const SAP_PER_LINK := 1.0
const SAP_EVERY := 15.0
const RIM := 0.22
const LINK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float flow = 0.55 + 0.45 * sin(UV.x * 18.0 - TIME * 5.0);
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * (0.6 + flow) * 1.4;
	ALPHA = edge * (0.5 + 0.5 * flow);
}
"""

static var _linked := {}

var _links := {}
var _scan := 0.0
var _sap := 0.0
var _material: ShaderMaterial


func _ready() -> void:
	name = "EnergyLinks"
	add_to_group("energy_links")
	var shader := Shader.new()
	shader.code = LINK_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader


func _exit_tree() -> void:
	_linked.clear()


## Income factor of a plant (+30 % while linked).
static func value_factor(plant: Node) -> float:
	return VALUE if _linked.has(plant.get_instance_id()) else 1.0


static func element_of(id: String) -> String:
	if LUNAR.has(id):
		return "lunar"
	if SOLAR.has(id):
		return "solar"
	return ""


func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 2.0
		_rebuild()
	if not _links.is_empty():
		_sap += delta
		if _sap >= SAP_EVERY:
			_sap = 0.0
			var magic := get_node_or_null("/root/NatureMagic")
			if magic:
				magic.add_energy(SAP_PER_LINK * _links.size())


func _rebuild() -> void:
	var manager := get_tree().get_first_node_in_group("plant_manager")
	var lunar := []
	var solar := []
	if manager:
		for plant in manager.plants():
			if not plant.is_inside_tree() or (plant as Node3D).global_position.y < 0.3:
				continue
			match element_of(str(Catalog.by_scene(plant.scene_file_path).get("id", ""))):
				"lunar":
					lunar.append(plant)
				"solar":
					solar.append(plant)
	# Every complementary pair close enough, nearest first.
	var pairs := []
	for a in lunar:
		for b in solar:
			var pa: Vector3 = a.global_position
			var pb: Vector3 = b.global_position
			var d := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			if d <= LINK_REACH and absf(pa.y - pb.y) < 0.15:
				pairs.append([d, a, b])
	pairs.sort_custom(func(x, y): return x[0] < y[0])
	var count := {}
	var wanted := {}
	var linked := {}
	for pair in pairs:
		var a: Node3D = pair[1]
		var b: Node3D = pair[2]
		if int(count.get(a, 0)) >= MAX_LINKS or int(count.get(b, 0)) >= MAX_LINKS:
			continue
		count[a] = int(count.get(a, 0)) + 1
		count[b] = int(count.get(b, 0)) + 1
		linked[a.get_instance_id()] = true
		linked[b.get_instance_id()] = true
		var key := "%d:%d:%s:%s" % [a.get_instance_id(), b.get_instance_id(), str(a.global_position.snapped(Vector3.ONE * 0.05)),
			str(b.global_position.snapped(Vector3.ONE * 0.05))]
		wanted[key] = [a, b]
	_linked = linked
	for key in _links.keys():
		if not wanted.has(key):
			if is_instance_valid(_links[key]):
				(_links[key] as Node).queue_free()
			_links.erase(key)
	for key in wanted:
		if not _links.has(key):
			var link := _filament(wanted[key][0], wanted[key][1])
			_links[key] = link
			_spark(link)


## A glowing arc from one pot rim to the other (a flat ribbon, turned to
## face up and sideways so it reads from the shop camera).
func _filament(a: Node3D, b: Node3D) -> MeshInstance3D:
	var from := a.global_position + Vector3(0, RIM, 0)
	var to := b.global_position + Vector3(0, RIM, 0)
	var span := from.distance_to(to)
	var side := (to - from).cross(Vector3.UP).normalized() * 0.018
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 14
	for i in steps:
		for k in 2:
			var u0 := float(i) / steps
			var u1 := float(i + 1) / steps
			for corner in [[u0, 0.0], [u1, 0.0], [u1, 1.0], [u0, 0.0], [u1, 1.0], [u0, 1.0]]:
				var u: float = corner[0]
				var v: float = corner[1]
				var p := from.lerp(to, u) + Vector3(0, sin(u * PI) * (0.12 + span * 0.12), 0)
				var offset := side if k == 0 else Vector3(0, 0.018, 0)
				tool.set_color(Color(0.5, 0.75, 1.0).lerp(Color(1.0, 0.72, 0.3), u))
				tool.set_uv(Vector2(u * span * 2.0, v))
				tool.add_vertex(p + offset * (v * 2.0 - 1.0))
	var link := MeshInstance3D.new()
	link.mesh = tool.commit()
	link.material_override = _material
	link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The vertices are in world space.
	link.top_level = true
	add_child(link)
	link.global_transform = Transform3D.IDENTITY
	return link


func _spark(link: MeshInstance3D) -> void:
	var magic := get_node_or_null("/root/NatureMagic")
	if magic:
		magic._spray(link.get_aabb().get_center(), Color(1.0, 0.85, 0.5), 0.2)
