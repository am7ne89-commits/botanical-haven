extends Node
## UIManager: one place that knows when a window is open over the shop.
## A few times a second it looks for an open modal window: any panel that
## covers a good part of the middle of the screen (a customer's consultation,
## the manager's dashboard, the grimoire, a contract, the codex, a station's
## panel...) or the catalogue drawer. While one is open:
##   - the floating HUD badges hide ("Vue d'ensemble", the Harmony & Charm
##     column and its chips: group "hud_floating" and HudTopStack), and the
##     3D speech bubbles and badges over the people (Visitor);
##   - clicks in the 3D scene behind a modal window are blocked
##     (DragSnapController reads Engine meta "modal_open"); the catalogue
##     drawer hides the badges but keeps the room clickable (placing).
## Everything comes back when the window closes. Created by EconomyUI.

const SCAN := 0.15
## A modal covers at least this share of the screen.
const MIN_SHARE := 0.1

var modal_open := false
var hud_hidden := false

var _tick := 0.0
var _panels: Array = []
var _list_tick := 0.0
var _hidden_by_me: Array = []


func _ready() -> void:
	add_to_group("ui_manager")
	# Phase 7: the botanical apothecary theme and field-journal pages.
	var look: Node = preload("res://scripts/botanical_ui.gd").new()
	look.name = "BotanicalUI"
	add_child(look)
	# The "Que faire maintenant ?" guide, also when the editor dropped its
	# autoload line from project.godot.
	# The live greenhouse title screen, over everything, once per launch.
	var title_layer := CanvasLayer.new()
	title_layer.layer = 20
	add_child(title_layer)
	# The estate overview (Vue générale), before the title so it shows under it.
	var overview: Node3D = preload("res://scripts/estate_overview.gd").new()
	add_child(overview)
	var title: Control = preload("res://scripts/live_title.gd").new()
	title.name = "LiveTitle"
	title_layer.add_child(title)
	if get_node_or_null("/root/NextSteps") == null:
		var guide: Node = preload("res://scripts/next_steps.gd").new()
		guide.name = "NextSteps"
		add_child(guide)
	Engine.set_meta("modal_open", false)
	Engine.set_meta("hud_hidden", false)
	print("🪟 UIManager prêt : badges masqués et clics 3D bloqués derrière les fenêtres")


func _process(delta: float) -> void:
	_tick -= delta
	_list_tick -= delta
	if _tick > 0.0:
		return
	_tick = SCAN
	if _list_tick <= 0.0:
		_list_tick = 2.0
		_panels = get_tree().current_scene.find_children("*", "PanelContainer", true, false) if get_tree().current_scene else []
		# Release polish: a window opens with a soft scale-and-fade (Juice).
		for panel in _panels:
			if is_instance_valid(panel) and not panel.has_meta("_juice_hooked"):
				panel.set_meta("_juice_hooked", true)
				panel.visibility_changed.connect(_on_panel_shown.bind(panel))
	var modal := _any_modal()
	var drawer := false
	for node in get_tree().get_nodes_in_group("hud_drawer"):
		if node.has_method("is_open") and node.is_open():
			drawer = true
	_set_state(modal, modal or drawer)


func _on_panel_shown(panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.visible or not _is_window(panel):
		return
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.call_deferred("open_panel", panel)


## A panel big enough and central enough to be a window over the shop.
func _is_window(control: Control) -> bool:
	if control.is_in_group("hud_drawer") or control.is_in_group("hud_top_stack") or control.is_in_group("hud_left_stack") or control.is_in_group("hud_top_band") or control.is_in_group("hud_floating"):
		return false
	var viewport := get_viewport().get_visible_rect().size
	var rect := control.get_global_rect()
	return rect.get_area() >= viewport.x * viewport.y * MIN_SHARE and Rect2(viewport * 0.2, viewport * 0.6).has_point(rect.get_center())


func _any_modal() -> bool:
	var viewport := get_viewport().get_visible_rect().size
	var screen := viewport.x * viewport.y
	var middle := Rect2(viewport * 0.2, viewport * 0.6)
	for panel in _panels:
		if not is_instance_valid(panel) or not (panel as Control).is_visible_in_tree():
			continue
		var control := panel as Control
		if control.is_in_group("hud_drawer") or control.is_in_group("hud_top_stack") or control.is_in_group("hud_left_stack") \
				or control.is_in_group("hud_top_band") or control.is_in_group("hud_floating"):
			continue
		var rect := control.get_global_rect()
		if rect.get_area() >= screen * MIN_SHARE and middle.has_point(rect.get_center()):
			return true
	return false


func _set_state(modal: bool, hide_hud: bool) -> void:
	if modal != modal_open:
		modal_open = modal
		Engine.set_meta("modal_open", modal)
	if hide_hud:
		# Hide (again, if their owner showed them meanwhile) the floating HUD.
		var floating: Array = get_tree().get_nodes_in_group("hud_floating") + get_tree().get_nodes_in_group("hud_top_container")
		# Phase 7: behind a modal page the HUD pills (top bar, zone ribbon) hide too.
		if modal:
			# (A pressed toggle such as the settings gear stays, to close its panel.)
			floating += get_tree().get_nodes_in_group("hud_top_band").filter(func(n): return not (n is BaseButton and n.toggle_mode and n.button_pressed))
		for node in floating:
			if node is CanvasItem and (node as CanvasItem).visible:
				(node as CanvasItem).visible = false
				if not _hidden_by_me.has(node):
					_hidden_by_me.append(node)
	elif hud_hidden:
		for node in _hidden_by_me:
			if is_instance_valid(node):
				(node as CanvasItem).visible = true
		_hidden_by_me.clear()
	if hide_hud != hud_hidden:
		hud_hidden = hide_hud
		Engine.set_meta("hud_hidden", hide_hud)
