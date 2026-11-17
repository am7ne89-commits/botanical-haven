class_name OrderBoard
## A small parchment panel over the game, for short readings (the notice
## board's orders, the crystal ball's visions). One at a time; "Fermer" or
## a new reading replaces it.

static func show_text(tree: SceneTree, title: String, text: String) -> void:
	var host: Node = tree.current_scene
	if host == null:
		return
	var old := host.get_node_or_null("OrderBoardLayer")
	if old:
		host.remove_child(old)
		old.queue_free()
	var layer := CanvasLayer.new()
	layer.name = "OrderBoardLayer"
	layer.layer = 40
	host.add_child(layer)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.96, 0.9, 0.76)
	paper.set_corner_radius_all(12)
	paper.set_content_margin_all(18)
	paper.border_color = Color(0.45, 0.3, 0.18)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.4)
	paper.shadow_size = 10
	panel.add_theme_stylebox_override("panel", paper)
	panel.custom_minimum_size = Vector2(520, 0)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", Color(0.4, 0.22, 0.1))
	box.add_child(heading)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(480, 0)
	body.add_theme_color_override("font_color", Color(0.28, 0.18, 0.1))
	box.add_child(body)
	var close := Button.new()
	close.text = TranslationServer.translate("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(layer.queue_free)
	box.add_child(close)
	panel.reset_size()
	var screen := tree.root.get_visible_rect().size
	panel.position = (screen - panel.get_combined_minimum_size()) * 0.5
