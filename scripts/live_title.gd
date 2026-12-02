extends Control
## Live greenhouse title screen (the game now starts straight in the shop,
## main.tscn). Once per launch:
##   - a parchment cover hides the first frames while the room loads (no
##     grey screen), then fades away on the whole estate seen from above
##     (EstateOverview, the Vue générale), where the player then picks a
##     place after Jouer / Continuer;
##   - the HUD stays hidden (the title panel counts as a window for
##     UIManager, which also blocks clicks in the room);
##   - a parchment and brass panel shows the "Botanical Haven" crest with
##     "Ouvrir la serre" (or "Continuer" when a save exists), "Nouvelle
##     partie" (three game modes on a parchment card, a fresh save and the
##     estate overview; the old intro scene is gone), "Paramètres"
##     and "Quitter";
##   - "Jouer" glides the camera back to the game view (1.2 s, cubic ease in
##     and out), fades the HUD in, and the counter glows with a welcome note
##     for the morning's first customer.
## Created by UIManager.

const GLIDE := 1.2
const SWAY := 18.0
const SWAY_SECONDS := 7.0

static var shown := false

var _panel: PanelContainer
var _sway: Tween
var _new_panel: PanelContainer
var _cover: Control
var _leaving := false


func _ready() -> void:
	# Once per launch, and not when arriving through the guild-letter opening.
	if shown or Engine.has_meta("came_from_intro"):
		shown = true
		queue_free()
		return
	shown = true
	Engine.set_meta("title_open", true)
	# Full screen (offsets too: under a CanvasLayer the anchors alone leave it 0 x 0),
	# in the botanical parchment-and-brass theme.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/botanical_theme.tres")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_build_cover()
	_hide_hud.call_deferred()
	# Let the room and its pieces load under the cover, then reveal the
	# shop and start the slow sway.
	_reveal()


func _reveal() -> void:
	# A few frames for the room, the Mother Tree and the first shaders.
	for i in 6:
		await get_tree().process_frame
	var waited := 0.0
	while get_tree().get_first_node_in_group("mother_tree") == null and waited < 3.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	# The whole estate from above (Vue générale) under the title card: after
	# Jouer the player picks where to go.
	var overview := get_tree().get_first_node_in_group("estate_overview")
	if overview and overview.has_method("open"):
		overview.open()
	var fade := _cover.create_tween()
	fade.tween_property(_cover, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_cover.queue_free)


## The usual 3/4 game view, a little closer, swaying slowly left and right.
func _start_sway() -> void:
	var camera := get_viewport().get_camera_3d()
	if _leaving or camera == null or camera.get("_target_yaw") == null:
		return
	var size_now = camera.get("_default_size")
	if size_now != null:
		# A little further out and higher than in play: the whole room in view.
		camera.set("_target_size", float(size_now) * 1.15)
	var high = camera.get("max_pitch")
	if high != null:
		camera.set("_target_pitch", float(high) - 6.0)
	_sway = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sway.tween_method(func(v: float): camera.set("_target_yaw", v), 0.0, SWAY, SWAY_SECONDS * 0.5)
	_sway.tween_method(func(v: float): camera.set("_target_yaw", v), SWAY, -SWAY, SWAY_SECONDS)
	_sway.tween_method(func(v: float): camera.set("_target_yaw", v), -SWAY, 0.0, SWAY_SECONDS * 0.5)


## A parchment cover with the title, over everything while the room loads.
func _build_cover() -> void:
	_cover = ColorRect.new()
	(_cover as ColorRect).color = Color("#F3EAD7")
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	var label := Label.new()
	label.text = "❦  Botanical Haven  ❦
" + tr("La serre s'éveille…")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color("#3E6B48"))
	_cover.add_child(label)


func _enter() -> void:
	if _leaving:
		return
	_leaving = true
	Engine.set_meta("title_open", false)
	if _sway:
		_sway.kill()
	if is_instance_valid(_cover):
		_cover.queue_free()
	Sfx.play("chord", -6.0)
	# Back to the game view: straight on, the usual zoom, in GLIDE seconds.
	var camera := get_viewport().get_camera_3d()
	if camera and camera.get("_target_yaw") != null:
		var glide := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		glide.tween_method(func(v: float): camera.set("_target_yaw", v), float(camera.get("_target_yaw")), 0.0, GLIDE)
		glide.tween_method(func(v: float): camera.set("_target_size", v), float(camera.get("_target_size")), float(camera.get("_default_size")), GLIDE)
		var play_pitch: float = float(camera.get("INTERIOR_PITCH")) if camera.get("interior") else float(camera.get("pitch"))
		glide.tween_method(func(v: float): camera.set("_target_pitch", v), float(camera.get("_target_pitch")), play_pitch, GLIDE)
	var fade := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(_panel, "modulate:a", 0.0, 0.6)
	for child in get_children():
		if child is ColorRect:
			fade.parallel().tween_property(child, "modulate:a", 0.0, 0.6)
	fade.tween_callback(func():
		_panel.visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE)
	get_tree().create_timer(GLIDE * 0.8).timeout.connect(_arrive)


const HUD_GROUPS := ["hud_top_band", "hud_left_stack", "hud_floating", "hud_drawer", "hud_top_stack"]


## While the title shows: the HUD hidden (also what appears a little later).
func _hide_hud() -> void:
	if _leaving or not is_inside_tree():
		return
	for group in HUD_GROUPS:
		for node in get_tree().get_nodes_in_group(group):
			if node is CanvasItem:
				(node as CanvasItem).modulate.a = 0.0
	get_tree().create_timer(0.3).timeout.connect(_hide_hud)


## The HUD fades in and the counter welcomes the morning.
func _arrive() -> void:
	for group in HUD_GROUPS:
		for node in get_tree().get_nodes_in_group(group):
			if node is CanvasItem:
				(node as CanvasItem).modulate.a = 0.0
				(node as CanvasItem).create_tween().tween_property(node, "modulate:a", 1.0, 0.9)
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	if desk:
		var juice := get_node_or_null("/root/Juice")
		if juice:
			juice.glow(desk, Color(1.0, 0.82, 0.4), 5.0)
		var note := Label3D.new()
		note.text = tr("Bonjour ! La boutique ouvre.\nSonne la cloche du comptoir pour accueillir un client.")
		note.font_size = 40
		note.pixel_size = 0.004
		note.outline_size = 10
		note.modulate = Color("#F6EFE2")
		note.outline_modulate = Color("#2B2620")
		note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		note.no_depth_test = true
		note.set_meta("hud_keep", true)
		desk.add_child(note)
		note.position = Vector3(0, 1.8, 0)
		var tween := note.create_tween()
		tween.tween_interval(7.0)
		tween.tween_property(note, "modulate:a", 0.0, 0.8)
		tween.tween_callback(note.queue_free)
	queue_free()


## "Nouvelle partie": no more old intro scene. A parchment card on the
## title itself: the three game modes as cards, a warning that the current
## save will be erased, then the shop starts afresh and the estate overview
## (Vue générale) opens so the player picks where to begin.
func _new_game() -> void:
	if is_instance_valid(_new_panel):
		_new_panel.visible = true
		return
	_panel.visible = false
	_new_panel = PanelContainer.new()
	add_child(_new_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_new_panel.add_child(column)
	var title := Label.new()
	title.text = "❦ " + tr("Nouvelle apothicairerie")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#3E6B48"))
	column.add_child(title)
	var warn := Label.new()
	warn.text = tr("Ta partie actuelle sera effacée. Choisis comment tu veux jouer :") if FileAccess.file_exists("user://save_game.json") \
		else tr("Choisis comment tu veux jouer :")
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.add_theme_color_override("font_color", Color("#7A3A20") if FileAccess.file_exists("user://save_game.json") else Color("#2B2620"))
	column.add_child(warn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var modes := [["story", "Mode Histoire", "Contrats, clients mystères, créatures et rangs de la Guilde, jour après jour.", Color("#3E6B48")],
		["sandbox", "Libre & Détente", "Or illimité, tout débloqué : décorer, cultiver et soigner en paix.", Color("#4F6FB0")],
		["challenge", "Défi Maître Alchimiste", "Clients deux fois plus fréquents et pressés, réputation qui compte double.", Color("#B5583A")]]
	for mode in modes:
		var card := Button.new()
		card.text = "%s\n\n%s" % [tr(str(mode[1])), tr(str(mode[2]))]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size = Vector2(210, 150)
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_font_size_override("font_size", 14)
		var style := StyleBoxFlat.new()
		style.bg_color = (mode[3] as Color).lerp(Color("#F6EFE2"), 0.82)
		style.border_color = mode[3]
		style.set_border_width_all(3)
		style.set_corner_radius_all(12)
		style.set_content_margin_all(12)
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = (mode[3] as Color).lerp(Color("#F6EFE2"), 0.6)
		card.add_theme_stylebox_override("normal", style)
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", hover)
		card.add_theme_color_override("font_color", Color("#2B2620"))
		card.add_theme_color_override("font_hover_color", Color("#2B2620"))
		card.pressed.connect(_start_new.bind(str(mode[0])))
		row.add_child(card)
	column.add_child(_button(tr("Retour"), func():
		_new_panel.visible = false
		_panel.visible = true))
	_new_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_new_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_new_panel.grow_vertical = Control.GROW_DIRECTION_BOTH


func _start_new(mode: String) -> void:
	Sfx.play("chord", -6.0)
	GameSettings.delete_save()
	GameState.set_game_mode(mode)
	# The fresh shop opens on the estate overview, no title again.
	Engine.set_meta("open_overview", true)
	get_tree().reload_current_scene()


func _settings() -> void:
	# The settings drawer (RoomSettingsUI) over the title.
	for node in get_tree().get_nodes_in_group("hud_top_band"):
		if node is Button and (node as Button).toggle_mode:
			(node as Button).button_pressed = true
			return


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(420, 0)
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var crest := Label.new()
	crest.text = "❦"
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_font_size_override("font_size", 34)
	crest.add_theme_color_override("font_color", Color("#B5894C"))
	column.add_child(crest)
	var title := Label.new()
	title.text = "Botanical Haven"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#3E6B48"))
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = tr("Apothicairerie botanique & serre enchantée")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color("#2B2620"))
	column.add_child(subtitle)
	var rule := ColorRect.new()
	rule.color = Color("#B5894C")
	rule.custom_minimum_size = Vector2(0, 2)
	column.add_child(rule)
	var has_save := FileAccess.file_exists("user://save_game.json") or FileAccess.file_exists("user://save_data.json")
	column.add_child(_button(tr("Continuer") if has_save else tr("Jouer"), _enter, true))
	if has_save:
		column.add_child(_button(tr("Nouvelle partie"), _new_game))
	column.add_child(_button(tr("Paramètres"), _settings))
	column.add_child(_button(tr("Quitter"), func(): get_tree().quit()))
	# A soft dark veil on the left so the parchment reads over the scene.
	var veil := ColorRect.new()
	veil.color = Color(0.1, 0.08, 0.06, 0.35)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.anchor_right = 0.5
	veil.anchor_bottom = 1.0
	add_child(veil)
	move_child(veil, 0)
	# The panel: left third of the screen, centred vertically.
	_panel.anchor_left = 0.08
	_panel.anchor_right = 0.08
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_left = 0.0
	_panel.offset_right = 420.0
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 1.2).set_delay(0.6)


func _button(text: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 17)
	if primary:
		var sage := StyleBoxFlat.new()
		sage.bg_color = Color("#3E6B48")
		sage.border_color = Color("#B5894C")
		sage.set_border_width_all(2)
		sage.set_corner_radius_all(12)
		sage.set_content_margin_all(8)
		button.add_theme_stylebox_override("normal", sage)
		var hover := sage.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#4C7F58")
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.add_theme_color_override("font_color", Color("#F6EFE2"))
		button.add_theme_color_override("font_hover_color", Color("#F6EFE2"))
	button.pressed.connect(action)
	return button
