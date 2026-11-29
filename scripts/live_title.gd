extends Control
## Live greenhouse title screen (the game now starts straight in the shop,
## main.tscn). Once per launch:
##   - the HUD stays hidden (the title panel counts as a window for
##     UIManager, which also blocks clicks in the room) while the camera
##     glides on a slow cinematic path past the sunbeams, the koi pond and
##     the plants towards the Mother Tree (CameraRig.cinematic), looping;
##   - a parchment and brass panel shows the "Botanical Haven" crest with
##     "Ouvrir la serre" (or "Continuer" when a save exists), "Nouvelle
##     partie" (the guild-letter opening, intro_sequence.tscn), "Paramètres"
##     and "Quitter";
##   - entering glides the camera back to the game view (2 s, cubic ease in
##     and out), fades the HUD in, and the counter glows with a welcome note
##     for the morning's first customer.
## Created by UIManager.

const NEW_GAME_SCENE := "res://scenes/intro_sequence.tscn"
const GLIDE := 2.0
const STOP := 6.5

static var shown := false

var _panel: PanelContainer
var _path: Array = []
var _stop := 0
var _timer: Timer
var _leaving := false


func _ready() -> void:
	# Once per launch, and not when arriving through the guild-letter opening.
	if shown or Engine.has_meta("came_from_intro"):
		shown = true
		queue_free()
		return
	shown = true
	# Full screen (offsets too: under a CanvasLayer the anchors alone leave it 0 x 0),
	# in the botanical parchment-and-brass theme.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/botanical_theme.tres")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_hide_hud.call_deferred()
	_timer = Timer.new()
	_timer.wait_time = STOP
	_timer.timeout.connect(_next_stop)
	add_child(_timer)
	# Let the room and its pieces load, then start the glide.
	get_tree().create_timer(1.2).timeout.connect(_start_path)


func _start_path() -> void:
	if _leaving:
		return
	_path = _waypoints()
	_next_stop()
	_timer.start()


## Sunbeams, the koi pond, a few plants on display, then the Mother Tree.
func _waypoints() -> Array:
	var points := []
	for landing in [Vector3(6.0, 1.2, 2.5), Vector3(10.5, 1.2, 1.2)]:
		points.append([landing, 8.0, 30.0, -18.0])
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("botanical_pond.tscn"):
			points.append([(node as Node3D).global_position + Vector3(0, 0.8, 0), 7.0, 32.0, 12.0])
			break
	var plants := get_tree().get_nodes_in_group("hero_plant")
	for i in mini(2, plants.size()):
		points.append([(plants[i] as Node3D).global_position + Vector3(0, 0.8, 0), 6.0, 28.0, -8.0 + i * 20.0])
	var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
	if tree:
		points.append([tree.global_position + Vector3(0, 1.6, 0), 8.5, 26.0, 6.0])
	return points


func _next_stop() -> void:
	var camera := get_viewport().get_camera_3d()
	if _leaving or _path.is_empty() or camera == null or not camera.has_method("cinematic"):
		return
	var stop: Array = _path[_stop % _path.size()]
	_stop += 1
	camera.cinematic(stop[0], float(stop[1]), float(stop[2]), float(stop[3]), STOP)


func _enter() -> void:
	if _leaving:
		return
	_leaving = true
	_timer.stop()
	Sfx.play("chord", -6.0)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("end_cinematic"):
		camera.end_cinematic(GLIDE)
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


func _new_game() -> void:
	# The guild-letter opening runs only when asked for from here.
	Engine.set_meta("intro_new_game", true)
	get_tree().change_scene_to_file(NEW_GAME_SCENE)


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
	column.add_child(_button(tr("Continuer") if has_save else tr("Ouvrir la serre"), _enter, true))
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
