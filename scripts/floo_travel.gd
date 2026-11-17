class_name FlooTravel
## Travelling between distant places of the map by Floo Powder: a swirl of
## green flames and golden sparkles fills the screen with a magical swoosh,
## the name of the destination appears, the scene changes behind it, then
## the flames fade away on arrival. The overlay lives on the tree's root so
## it outlasts the scene change.
##   FlooTravel.go(get_tree(), "res://scenes/...", "Marais Murmurant")

const FLAME := Color(0.25, 0.95, 0.45)
const GOLD := Color(1.0, 0.82, 0.35)

static var _busy := false


static func go(tree: SceneTree, scene: String, place_name: String) -> void:
	if _busy or tree == null:
		return
	_busy = true
	var layer := CanvasLayer.new()
	layer.layer = 110
	tree.root.add_child(layer)
	var screen := tree.root.get_visible_rect().size
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.12, 0.05)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.modulate.a = 0.0
	layer.add_child(veil)
	# Green flames rising from the bottom of the screen, golden sparkles
	# swirling through them.
	for k in 2:
		var flames := CPUParticles2D.new()
		flames.amount = 90 if k == 0 else 60
		flames.lifetime = 1.4
		flames.position = Vector2(screen.x * 0.5, screen.y + 20.0)
		flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		flames.emission_rect_extents = Vector2(screen.x * 0.55, 10.0)
		flames.direction = Vector2(0, -1)
		flames.spread = 25.0 if k == 0 else 60.0
		flames.gravity = Vector2(0, -280.0 if k == 0 else -120.0)
		flames.initial_velocity_min = 260.0 if k == 0 else 120.0
		flames.initial_velocity_max = 520.0 if k == 0 else 420.0
		flames.orbit_velocity_min = 0.0 if k == 0 else -0.4
		flames.orbit_velocity_max = 0.0 if k == 0 else 0.4
		flames.scale_amount_min = 6.0 if k == 0 else 2.0
		flames.scale_amount_max = 16.0 if k == 0 else 5.0
		var ramp := Gradient.new()
		var tint := FLAME if k == 0 else GOLD
		ramp.set_color(0, Color(tint.lightened(0.4), 0.95))
		ramp.set_color(1, Color(tint, 0.0))
		flames.color_ramp = ramp
		layer.add_child(flames)
		flames.emitting = true
	var label := Label.new()
	label.text = TranslationServer.translate("Poudre de Cheminette… %s !") % place_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.custom_minimum_size = Vector2(screen.x * 0.8, 0)
	label.position = Vector2(screen.x * 0.1, screen.y * 0.45)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.25, 0.1))
	label.add_theme_constant_override("outline_size", 10)
	label.modulate.a = 0.0
	layer.add_child(label)
	Sfx.play("sparkle", 0.0, 0.8)
	Sfx.play("chime", -6.0, 1.2)
	var tween := layer.create_tween()
	tween.tween_property(veil, "modulate:a", 0.92, 0.55)
	tween.parallel().tween_property(label, "modulate:a", 1.0, 0.45)
	tween.parallel().tween_property(label, "scale", Vector2(1.05, 1.05), 0.6)
	tween.tween_interval(0.35)
	tween.tween_callback(func(): tree.change_scene_to_file(scene))
	tween.tween_interval(0.6)
	tween.tween_callback(func(): Sfx.play("sparkle", -4.0, 1.3))
	tween.tween_property(veil, "modulate:a", 0.0, 0.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func():
		_busy = false
		layer.queue_free())
