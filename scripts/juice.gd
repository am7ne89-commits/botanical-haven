extends Node
## Juice (autoload, release polish): small Tween animations that make every
## interaction feel handled, all TRANS_BACK / EASE_OUT and short:
##   - a plant gently bounces when watered, pruned, misted, wiped or charmed
##     (EventBus.plant_cared), from its own scale;
##   - coins arc from the sale up into the HUD's money counter
##     (EventBus.sale_made), which gives a little pop when they land;
##   - windows open with a soft scale-and-fade (UIManager calls open_panel);
##   - glow(): a warm outline that pulses on a plant for a moment (spells).
## Nothing runs per frame: each effect is its own tween.

const COIN_ICON := "res://assets/icons/coin.svg"
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform float strength = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint.rgb * (0.08 + rim * 0.9) * strength;
}
"""

var _layer: CanvasLayer
var _glow_shader: Shader


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	EventBus.plant_cared.connect(func(plant, _action): bounce(plant))
	EventBus.sale_made.connect(func(amount): _coins_to_hud(int(amount)))


## A soft squash-and-stretch from the object's current scale.
func bounce(object) -> void:
	if not (object is Node3D) or not is_instance_valid(object) or not object.is_inside_tree():
		return
	if object.has_meta("_juice_bouncing"):
		return
	object.set_meta("_juice_bouncing", true)
	var rest: Vector3 = object.scale
	var tween := (object as Node3D).create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(object, "scale", rest * Vector3(1.08, 0.9, 1.08), 0.08)
	tween.tween_property(object, "scale", rest * Vector3(0.97, 1.06, 0.97), 0.12)
	tween.tween_property(object, "scale", rest, 0.22)
	tween.tween_callback(func():
		if is_instance_valid(object):
			object.remove_meta("_juice_bouncing"))


## A warm outline pulsing on an object for `seconds` (tint: the spell's colour).
func glow(object: Node3D, tint: Color, seconds := 1.6) -> void:
	if object == null or not is_instance_valid(object):
		return
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER
	var material := ShaderMaterial.new()
	material.shader = _glow_shader
	material.set_shader_parameter("tint", tint)
	var meshes: Array = []
	for mesh in object.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance.visible and instance.material_overlay == null:
			instance.material_overlay = material
			meshes.append(instance)
	var tween := object.create_tween()
	tween.tween_method(func(v: float): material.set_shader_parameter("strength", v), 0.0, 1.2, 0.25)
	tween.tween_method(func(v: float): material.set_shader_parameter("strength", v), 1.2, 0.0, seconds)
	tween.tween_callback(func():
		for instance in meshes:
			if is_instance_valid(instance) and instance.material_overlay == material:
				instance.material_overlay = null)


## A window's entrance: from 96 % and transparent to full, with a little overshoot.
func open_panel(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel) or panel.has_meta("_juice_opening"):
		return
	panel.set_meta("_juice_opening", true)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.96, 0.96)
	panel.modulate.a = 0.0
	var tween := panel.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.22)
	tween.tween_property(panel, "modulate:a", 1.0, 0.16)
	tween.chain().tween_callback(func():
		if is_instance_valid(panel):
			panel.remove_meta("_juice_opening"))


## A few coins fly from the counter (or the middle of the screen) up into
## the money counter of the HUD, which pops as they land.
func _coins_to_hud(amount: int) -> void:
	if amount <= 0:
		return
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	var counter = ui.get("_money_label") if ui else null
	if not (counter is Control) or not (counter as Control).is_visible_in_tree():
		return
	var target: Vector2 = (counter as Control).get_global_rect().get_center()
	var start := get_viewport().get_visible_rect().size * Vector2(0.5, 0.55)
	var camera := get_viewport().get_camera_3d()
	var desk := get_tree().get_first_node_in_group("counter_customers")
	var npc = desk.get("_npc") if desk else null
	if camera and npc is Node3D and is_instance_valid(npc) and not camera.is_position_behind(npc.global_position):
		start = camera.unproject_position(npc.global_position + Vector3(0, 1.2, 0))
	var texture: Texture2D = load(COIN_ICON) if ResourceLoader.exists(COIN_ICON) else null
	var count := clampi(amount / 25 + 3, 3, 7)
	for i in count:
		var coin := TextureRect.new()
		coin.texture = texture
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if texture == null:
			coin.modulate = Color("#D9A93E")
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.size = Vector2(22, 22)
		coin.position = start + Vector2(randf_range(-24, 24), randf_range(-12, 12))
		_layer.add_child(coin)
		var peak := (coin.position + target) * 0.5 + Vector2(randf_range(-60, 60), -120)
		var from := coin.position
		var tween := coin.create_tween()
		tween.tween_interval(i * 0.06)
		tween.tween_method(_fly.bind(coin, from, peak, target), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_callback(coin.queue_free)
		if i == count - 1:
			tween.tween_callback(func(): _pop_counter(counter))


## One coin along its arc (a quadratic curve through `peak`).
func _fly(t: float, coin: Control, from: Vector2, peak: Vector2, target: Vector2) -> void:
	if is_instance_valid(coin):
		coin.position = from.lerp(peak, t).lerp(peak.lerp(target, t), t) - coin.size * 0.5 * t


func _pop_counter(counter) -> void:
	if not is_instance_valid(counter):
		return
	var label := counter as Control
	label.pivot_offset = label.size * 0.5
	var tween := label.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2(1.18, 1.18), 0.08)
	tween.tween_property(label, "scale", Vector2.ONE, 0.2)
