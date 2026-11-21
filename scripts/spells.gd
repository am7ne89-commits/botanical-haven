class_name Spells
## The charms of the Grimoire of Enchantments (SpellLectern), cast on a
## plant of the shop:
##   grow     Croissance Rapide       one growth stage at once
##   aura     Aura Bioluminescente    the plant glows softly for two days
##                                    (+15 % income, a magic charm for Harmony)
##   crystal  Floraison Cristalline   the plant opens in bloom, levitates a
##                                    little over a glowing rune halo on the
##                                    floor for two days (+25 % income)
## Saved in the plant's stats ("spell", "spell_day"); apply() shows a charm
## again when the plant is loaded (PlantManager._apply_stage_look).

const SPELLS := {
	"grow": {"name": "Croissance Rapide", "price": 40, "days": 0, "income": 0.0, "color": Color(0.55, 1.0, 0.55)},
	"aura": {"name": "Aura Bioluminescente", "price": 60, "days": 2, "income": 0.15, "color": Color(0.45, 0.95, 1.0)},
	"crystal": {"name": "Floraison Cristalline", "price": 90, "days": 2, "income": 0.25, "color": Color(0.85, 0.7, 1.0)},
}
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.8, 0.7, 1.0, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring = smoothstep(0.04, 0.0, abs(r - 0.82)) + smoothstep(0.03, 0.0, abs(r - 0.62)) * 0.7;
	float runes = step(0.62, r) * step(r, 0.82) * step(0.6, fract(a * 12.0 / 6.2831 + TIME * 0.05)) * 0.5;
	float pulse = 0.7 + 0.3 * sin(TIME * 2.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp((ring + runes) * pulse, 0.0, 1.0);
}
"""


static func _today(tree: SceneTree) -> int:
	var calendar := tree.get_first_node_in_group("event_manager")
	return int(calendar.get("day")) if calendar else 0


## The charm still working on a plant ("" when none or worn off).
static func active(plant: Node) -> String:
	if not plant.has_meta("plant_state"):
		return ""
	var state := RoomState.plant(plant)
	var id := str(state.get("spell", ""))
	if id == "" or not SPELLS.has(id):
		return ""
	if _today(plant.get_tree()) > int(state.get("spell_day", 0)) + int(SPELLS[id].days):
		return ""
	return id


static func income_bonus(plant: Node) -> float:
	var id := active(plant)
	return float(SPELLS[id].income) if id != "" else 0.0


## Casts a charm (the price is paid by the caller).
static func cast(plant: Node3D, id: String) -> void:
	var tree := plant.get_tree()
	var state := RoomState.plant(plant)
	var manager := tree.get_first_node_in_group("plant_manager")
	if id == "grow" or id == "crystal":
		var target := 3 if id == "crystal" else mini(3, int(state.stage) + 1)
		if int(state.stage) < target:
			state.stage = target
			state.growth = 0.0
			if manager:
				manager._apply_stage_look(plant, true)
				manager.plant_grew.emit(plant, int(state.stage))
	if int(SPELLS[id].days) > 0:
		state.spell = id
		state.spell_day = _today(tree)
	_burst(plant, SPELLS[id].color)
	apply(plant)
	tree.root.get_node("/root/EventBus").plant_cared.emit(plant, "enchant")


## Shows (or clears) the charm on the plant.
static func apply(plant: Node3D) -> void:
	var id := active(plant)
	var aura := plant.get_node_or_null("SpellAura")
	var halo := plant.get_node_or_null("SpellHalo")
	if id == "":
		for node in [aura, halo]:
			if node:
				node.queue_free()
		_levitate(plant, false)
		return
	var color: Color = SPELLS[id].color
	if aura == null:
		aura = OmniLight3D.new()
		aura.name = "SpellAura"
		aura.light_energy = 0.9
		aura.omni_range = 1.4
		aura.shadow_enabled = false
		aura.position = Vector3(0, 0.5, 0)
		aura.set_meta("own_evening", true)
		plant.add_child(aura)
		var motes := CPUParticles3D.new()
		motes.name = "Motes"
		motes.amount = 12
		motes.lifetime = 2.5
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		motes.emission_sphere_radius = 0.35
		motes.direction = Vector3.UP
		motes.spread = 40.0
		motes.initial_velocity_min = 0.05
		motes.initial_velocity_max = 0.15
		motes.gravity = Vector3.ZERO
		var quad := QuadMesh.new()
		quad.size = Vector2(0.03, 0.03)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_color = color
		quad.material = m
		motes.mesh = quad
		aura.add_child(motes)
	aura.light_color = color
	if id == "crystal":
		if halo == null:
			halo = MeshInstance3D.new()
			halo.name = "SpellHalo"
			var quad := QuadMesh.new()
			quad.size = Vector2(1.0, 1.0)
			quad.orientation = PlaneMesh.FACE_Y
			halo.mesh = quad
			var shader := Shader.new()
			shader.code = HALO_SHADER
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("tint", color)
			halo.material_override = material
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halo.position = Vector3(0, 0.02, 0)
			plant.add_child(halo)
		_levitate(plant, true)
	else:
		if halo:
			halo.queue_free()
		_levitate(plant, false)


## The plant's model floats a few centimetres over its halo.
static func _levitate(plant: Node3D, on: bool) -> void:
	var model := plant.get_node_or_null("Model") as Node3D
	if model == null:
		return
	var running = plant.get_meta("_spell_float") if plant.has_meta("_spell_float") else null
	if not on and running is Tween:
		running.kill()
		model.position.y = float(plant.get_meta("_spell_float_y", model.position.y))
		plant.remove_meta("_spell_float")
	elif on and not (running is Tween):
		var base_y: float = model.position.y
		plant.set_meta("_spell_float_y", base_y)
		var tween := model.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tween.tween_property(model, "position:y", base_y + 0.12, 1.8)
		tween.tween_property(model, "position:y", base_y + 0.07, 1.8)
		plant.set_meta("_spell_float", tween)


static func _burst(plant: Node3D, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.6
	p.explosiveness = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.45
	p.emission_ring_inner_radius = 0.35
	p.emission_ring_height = 0.02
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, -0.3, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = color
	quad.material = m
	p.mesh = quad
	plant.add_child(p)
	p.position = Vector3(0, 0.05, 0)
	p.emitting = true
	plant.get_tree().create_timer(2.2).timeout.connect(p.queue_free)
	Sfx.play("sparkle", -4.0, 0.9)
