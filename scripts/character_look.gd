class_name CharacterLook
## The cozy storybook look and the faces of the characters.
##
## stylize(model): every surface of a character model gets the cozy toon/rim
## shader (shaders/cozy_character.gdshader) with its own colour or texture;
## the settings follow the material's name: "Skin"/"Blush"/"Lid" get the
## subsurface warmth, "Eye" a sharp glossy highlight and no rim,
## "Catchlight" glows white, "Brass"/"Lens" shine. One shader material per
## source material (shared between every character that uses it).
##
## set_expression(node, expression): the faces modelled in Blender carry
## three blend shapes, Happy, Surprised and Sad_Sick; the game's expressions
## ("smile", "surprised", "sad", "sick", "thinking", "neutral") blend
## smoothly between them. Models without them are left alone.
##
## react(tree, expression, seconds): the shop's expressive characters (group
## "expressive": the apothecary and the staff) all show an expression for a
## moment, then relax.

const SHADER := preload("res://shaders/stylized_pbr.gdshader")
const OUTLINE := preload("res://shaders/stylized_outline.gdshader")
## Characters: Happy, Surprised, Sad_Sick. Creature patients: Sick,
## Healed_Happy.
const SHAPES := ["Happy", "Happy_Smile", "Surprised", "Sad_Sick", "Concerned", "Sick", "Healed_Happy", "Frown"]
const EXPRESSIONS := {
	"smile": {"Happy": 1.0, "Happy_Smile": 1.0, "Healed_Happy": 1.0},
	"happy": {"Happy": 1.0, "Happy_Smile": 1.0, "Healed_Happy": 1.0},
	"surprised": {"Surprised": 1.0},
	"sad": {"Sad_Sick": 1.0, "Concerned": 1.0, "Sick": 1.0},
	"sick": {"Sad_Sick": 1.0, "Concerned": 1.0, "Sick": 1.0},
	"thinking": {"Sad_Sick": 0.25, "Concerned": 0.4, "Surprised": 0.15},
	# Impatience (a customer kept waiting): the Frown shape.
	"impatient": {"Frown": 1.0, "Concerned": 0.2},
}
const BLEND_TIME := 0.25



## The shared cozy materials live on the scene tree's root (freed with it
## when the game closes, so nothing is left behind).
static func _cache() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	if not tree.root.has_meta("_cozy_materials"):
		tree.root.set_meta("_cozy_materials", {})
	return tree.root.get_meta("_cozy_materials")


## Puts the cozy shader on every mesh of `model` (once).
static func stylize(model: Node) -> void:
	if model == null or model.has_meta("_cozy"):
		return
	model.set_meta("_cozy", true)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var source: Material = mesh.get_active_material(i)
			if source is ShaderMaterial:
				continue
			# See-through parts (crystal horns, glass) keep their own material.
			if source is BaseMaterial3D and source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			mesh.set_surface_override_material(i, cozy_material(source))


## The cozy version of a material (cached).
static func cozy_material(source: Material) -> ShaderMaterial:
	var materials := _cache()
	var key: Variant = source if source else "default"
	if materials.has(key):
		return materials[key]
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var name := String(source.resource_name) if source else ""
	material.resource_name = name
	var color := Color.WHITE
	if source is BaseMaterial3D:
		color = source.albedo_color
		if source.albedo_texture:
			material.set_shader_parameter("albedo_texture", source.albedo_texture)
			material.set_shader_parameter("use_texture", true)
		if source.normal_enabled and source.normal_texture:
			material.set_shader_parameter("normal_texture", source.normal_texture)
			material.set_shader_parameter("use_normal", true)
		if source.emission_enabled:
			material.set_shader_parameter("emission_color", source.emission)
			material.set_shader_parameter("emission_energy", source.emission_energy_multiplier)
	material.set_shader_parameter("albedo", color)
	var lower := name.to_lower()
	if lower.contains("skin") or lower.contains("blush") or lower.contains("lid"):
		material.set_shader_parameter("skin_warmth", 1.0)
		material.set_shader_parameter("shadow_tint", Color(0.78, 0.45, 0.45))
	if lower.contains("eye") or lower.contains("lash") or lower.contains("mouth"):
		material.set_shader_parameter("rim_strength", 0.0)
		material.set_shader_parameter("gloss", 0.9 if lower.contains("eye") else 0.0)
	if lower.contains("catchlight"):
		material.set_shader_parameter("rim_strength", 0.0)
		material.set_shader_parameter("emission_color", Color.WHITE)
		material.set_shader_parameter("emission_energy", 1.4)
	if lower.contains("brass") or lower.contains("lens"):
		material.set_shader_parameter("gloss", 0.7)
		material.set_shader_parameter("rim_strength", 0.8)
	# A subtle ink outline, except on the small face details.
	var detail := false
	for word in ["eye", "catch", "lash", "mouth", "lip", "blush", "pupil", "iris", "lens", "brow", "skin", "nose"]:
		if lower.contains(word):
			detail = true
	if not detail:
		var ink := ShaderMaterial.new()
		ink.shader = OUTLINE
		material.next_pass = ink
	materials[key] = material
	return material


## A tinted copy of a cozy material (staff outfits, bestiary colours).
static func tinted(source: ShaderMaterial, color: Color, glow := 0.0, hue := false) -> ShaderMaterial:
	var material := source.duplicate() as ShaderMaterial
	var value: Variant = source.get_shader_parameter("albedo")
	var original: Color = value if value is Color else Color.WHITE
	var result := original
	if hue:
		if original.s > 0.25:
			# Keep enough saturation and depth for the colour to read.
			result = Color.from_hsv(color.h, clampf(maxf(original.s, color.s * 0.8), 0.35, 1.0), clampf(lerpf(original.v, color.v, 0.5), 0.25, 0.85), original.a)
		else:
			return material
	else:
		result = original * color
	material.set_shader_parameter("albedo", result)
	if glow > 0.0:
		# A soft glow in the part's own colour, never a flat white.
		material.set_shader_parameter("emission_color", result)
		material.set_shader_parameter("emission_energy", minf(glow, 1.0) * 0.35)
	return material


## True when the model has the Blender face shapes.
static func has_face(node: Node) -> bool:
	return not _faces(node).is_empty()


## Blends the face toward an expression.
static func set_expression(node: Node, expression: String) -> void:
	var faces := _faces(node)
	if faces.is_empty():
		return
	var weights: Dictionary = EXPRESSIONS.get(expression, {})
	if node.has_meta("_face_tween"):
		var old: Variant = node.get_meta("_face_tween")
		if old is Tween and old.is_valid():
			old.kill()
	var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	node.set_meta("_face_tween", tween)
	for mesh in faces:
		for shape in SHAPES:
			var index: int = mesh.find_blend_shape_by_name(shape)
			if index < 0:
				continue
			var target := float(weights.get(shape, 0.0))
			var face: MeshInstance3D = mesh
			tween.tween_method(func(weight: float): face.set_blend_shape_value(index, weight), face.get_blend_shape_value(index), target, BLEND_TIME)


## A blink: the "Blink" shape closes the eyelids and opens them again
## (on its own, so it never fights the expression).
static func blink(node: Node) -> void:
	for mesh in _faces(node):
		var index: int = mesh.find_blend_shape_by_name("Blink")
		if index < 0:
			continue
		var face: MeshInstance3D = mesh
		var tween := face.create_tween()
		tween.tween_method(func(w: float): face.set_blend_shape_value(index, w), 0.0, 1.0, 0.07)
		tween.tween_interval(0.04)
		tween.tween_method(func(w: float): face.set_blend_shape_value(index, w), 1.0, 0.0, 0.1)


## Every expressive character shows `expression` for `seconds`, then relaxes.
static func react(tree: SceneTree, expression: String, seconds := 2.5) -> void:
	if tree == null:
		return
	for node in tree.get_nodes_in_group("expressive"):
		if is_instance_valid(node) and node.has_method("set_expression"):
			node.set_expression(expression)
			var ref: WeakRef = weakref(node)
			tree.create_timer(seconds).timeout.connect(func():
				var still: Node = ref.get_ref()
				if still:
					still.set_expression("neutral"))


static func _faces(node: Node) -> Array:
	var list := []
	var model := node.get_node_or_null("Model") if node else null
	if model == null:
		return list
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh and mesh.get_blend_shape_count() > 0:
			list.append(mesh)
	return list
