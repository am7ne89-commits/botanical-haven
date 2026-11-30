extends Node
## Keeps the top of the screen tidy, a few times a second (no per-frame
## work):
##   - the top bar (economy_ui.top_bar, a flow container) wraps into rows
##     before it reaches the zone buttons on the right;
##   - the "hud_top_band" controls (top bar, zone buttons, gear, camera)
##     form the band; what sits under it moves down with it: the
##     "hud_left_stack" controls on the left ("You are here", status) and
##     the "hud_top_stack" ones in the middle (Harmony & Charm, challenge,
##     VIP, event): they live in one centred VBoxContainer ("HudTopStack",
##     in their "hud_order"), so they can never overlap; the passing
##     messages ("hud_fade", faded in and out) sit just under it;
##   - floating 3D labels (Label3D drawn on top of everything or turned to
##     the camera: markers, signs, "?" emotes) are made compact and hidden;
##     each one shows only while the mouse is over the thing it belongs to
##     (a customer, the counter, the cauldron...), as a small tooltip. Speech
##     bubbles stay as they are (they are short-lived).

const GAP := 8.0
const LABEL_MAX_PIXEL := 0.0032
const LABEL_MAX_FONT := 52

var top_bar: Control
var _stack: VBoxContainer
var _timer := 0.0
var _labels: Array = []
var _label_scan := 0.0
## What the mouse is over (the object and its parents), for the tooltips.
var _hovered: Array = []


func _process(delta: float) -> void:
	_timer -= delta
	_label_scan -= delta
	if _label_scan <= 0.0:
		_label_scan = 1.0
		_scan_labels()
	if _timer > 0.0:
		return
	_timer = 0.1
	var band := _layout_band()
	_stack_left(band)
	_stack_middle(band)
	_update_hover()
	_guard_labels(band)


## Wraps the top bar before the zone buttons; returns the band's bottom.
func _layout_band() -> float:
	var viewport := get_viewport().get_visible_rect().size
	var right_edge := viewport.x - 16.0
	var bottom := 0.0
	for control in get_tree().get_nodes_in_group("hud_top_band"):
		if not (control is Control) or not control.is_visible_in_tree() or control == top_bar:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.y < 140.0:
			right_edge = minf(right_edge, rect.position.x)
			bottom = maxf(bottom, rect.end.y)
	if top_bar and top_bar.is_visible_in_tree():
		var width := maxf(320.0, right_edge - top_bar.global_position.x - 16.0)
		if absf(top_bar.size.x - width) > 1.0:
			top_bar.size.x = width
		top_bar.size.y = 0.0
		bottom = maxf(bottom, top_bar.get_global_rect().end.y)
	return bottom


func _stack_left(band: float) -> void:
	var y := (top_bar.get_global_rect().end.y if top_bar else band) + 4.0
	for control in _ordered("hud_left_stack"):
		control.global_position.y = y
		# A label not yet resized (new text) still reports its old height:
		# its minimum size is the real one, so nothing below overlaps it.
		y += maxf(control.size.y, control.get_combined_minimum_size().y) + 6.0
	# The catalogue drawer starts under them (never lower than mid-screen).
	var limit := get_viewport().get_visible_rect().size.y * 0.45
	for drawer in get_tree().get_nodes_in_group("hud_drawer"):
		drawer.set_top(minf(maxf(y + 4.0, 120.0), limit))


## The middle column: a VBoxContainer centred under the band holds the
## status chips; the passing messages go just under it.
func _stack_middle(band: float) -> void:
	var viewport := get_viewport().get_visible_rect().size
	if _stack == null or not is_instance_valid(_stack):
		_stack = VBoxContainer.new()
		_stack.name = "HudTopStack"
		_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
		_stack.add_theme_constant_override("separation", int(GAP) - 2)
		_stack.add_to_group("hud_top_container")
		get_parent().add_child(_stack)
	var members := []
	for node in get_tree().get_nodes_in_group("hud_top_stack"):
		if node is Control and not node.has_meta("hud_fade"):
			members.append(node)
	members.sort_custom(func(a, b): return int(a.get_meta("hud_order", 0)) < int(b.get_meta("hud_order", 0)))
	for i in members.size():
		var control: Control = members[i]
		if control.get_parent() != _stack:
			control.reparent(_stack, false)
			control.set_anchors_preset(Control.PRESET_TOP_LEFT)
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if control.get_index() != i:
			_stack.move_child(control, i)
	var wanted := _stack.get_combined_minimum_size()
	_stack.size = wanted
	# Clear of everything in the top band (the day line under the zone
	# buttons above all), with a little air: never on top of each other.
	var top := band + GAP + 6.0
	for control in get_tree().get_nodes_in_group("hud_top_band"):
		if control is Control and control.is_visible_in_tree():
			for part in [control] + control.find_children("*", "Control", true, false):
				var r: Rect2 = (part as Control).get_global_rect()
				if r.size.y > 1.0 and r.intersects(Rect2(Vector2((viewport.x - wanted.x) * 0.5, top), wanted).grow(4.0)):
					top = r.end.y + GAP + 6.0
	_stack.global_position = Vector2((viewport.x - wanted.x) * 0.5, top)
	var y := top + (wanted.y + GAP if wanted.y > 1.0 else 0.0)
	for control in _ordered("hud_top_stack"):
		if control.has_meta("hud_fade"):
			control.global_position = Vector2((viewport.x - control.size.x) * 0.5, y)
			y += control.size.y + GAP


func _ordered(group: String) -> Array:
	var list := []
	for node in get_tree().get_nodes_in_group(group):
		if node is Control and node.is_visible_in_tree() and node.modulate.a > 0.02:
			list.append(node)
	list.sort_custom(func(a, b): return int(a.get_meta("hud_order", 0)) < int(b.get_meta("hud_order", 0)))
	return list


## The floating labels: drawn over everything (no depth test), so made
## smaller and crisper once, then watched.
func _scan_labels() -> void:
	_labels.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	for bubble in scene.find_children("MagicBubble", "Node3D", true, false):
		bubble.visible = false
	for label in scene.find_children("*", "Label3D", true, false):
		if not label.no_depth_test and label.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		# Badges meant to stay on screen (NatureMagic's Botanical Sight).
		if label.has_meta("hud_keep"):
			continue
		if not label.has_meta("_compact"):
			label.set_meta("_compact", true)
			label.font_size = mini(label.font_size, LABEL_MAX_FONT)
			label.pixel_size = minf(label.pixel_size, LABEL_MAX_PIXEL)
			# Speech bubbles keep their thick white outline (their bubble).
			if label.outline_size < 20:
				label.outline_size = mini(label.outline_size, 8)
			label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_labels.append(label)


## The object under the mouse (any collider), with its parents.
func _update_hover() -> void:
	_hovered.clear()
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.get_world_3d() == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(mouse) * 60.0)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = hit.get("collider") if not hit.is_empty() else null
	for i in 4:
		if node == null or node == get_tree().current_scene:
			break
		_hovered.append(node)
		node = node.get_parent()


## True when the label belongs to the object under the mouse.
func _owner_hovered(label: Node) -> bool:
	if _hovered.is_empty():
		return false
	var node := label.get_parent()
	for i in 4:
		if node == null:
			return false
		if _hovered.has(node):
			return true
		node = node.get_parent()
	return false


## Floating labels are hidden, except as a tooltip over their hovered
## owner (and never under the top band). Uses transparency, so the owner's
## own "visible" is left alone.
func _guard_labels(band: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var limit := band + 6.0
	for label in _labels:
		if not is_instance_valid(label) or not label.is_visible_in_tree():
			continue
		var hidden := true
		var bubble: bool = label.outline_size >= 20
		# A long speech line is a small icon; in full under the mouse.
		if bubble and label.has_meta("full_text"):
			var wanted := str(label.get_meta("full_text")) if _owner_hovered(label) else str(label.get_meta("icon_text", label.text))
			if label.text != wanted:
				label.text = wanted
		if not camera.is_position_behind(label.global_position):
			var at := camera.unproject_position(label.global_position)
			hidden = at.y < limit or (not bubble and not _owner_hovered(label))
		# Through the colours' alpha (geometry transparency is not drawn by
		# the Compatibility renderer); the label's own alpha is remembered.
		if not label.has_meta("_alpha"):
			label.set_meta("_alpha", Vector2(label.modulate.a, label.outline_modulate.a))
		var alpha: Vector2 = Vector2.ZERO if hidden else label.get_meta("_alpha")
		if absf(label.modulate.a - alpha.x) > 0.01:
			label.modulate.a = alpha.x
			label.outline_modulate.a = alpha.y
