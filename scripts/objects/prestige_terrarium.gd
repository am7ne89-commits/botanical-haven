extends "res://scripts/objects/model_prop.gd"
## The prestige trophy (assets/models/furniture/prestige_terrarium.glb,
## Blender): a glass-and-brass terrarium dome with a golden fern inside and
## a crown of five brass stars, one lit for each prestige tier reached
## (Prestige). Click it to read the prestige stars, the critics' last
## reviews and the rewards still to come.

var _layer: CanvasLayer
var _body: VBoxContainer


func _ready() -> void:
	super._ready()
	add_to_group("prestige_display")
	EventBus.object_placed.connect(_on_placed)
	refresh_prestige.call_deferred()


func _on_placed(object: Node3D) -> void:
	if object == self:
		refresh_prestige.call_deferred()


## One star of the crown per tier reached, and the first one always.
func refresh_prestige() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	var lit := clampi(Prestige.tier_index() + 2, 1, 5)
	for i in 5:
		var star := model.find_child("Star_%d" % (i + 1), true, false) as Node3D
		if star:
			star.visible = i < lit
	if _layer and _layer.visible:
		_refresh()


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.88, 0.96)
	style.border_color = Color(0.78, 0.6, 0.25)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(480, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Prestige de la boutique"), 20, Color(0.6, 0.45, 0.12)))
	_body.add_child(_label(tr("Étoiles de prestige : %d") % Prestige.stars(), 16, Color(0.3, 0.24, 0.18)))
	_body.add_child(_label(tr("Tous les quelques jours, un critique botanique ou un collectionneur célèbre inspecte la santé des plantes et l'harmonie du décor."),
		13, Color(0.45, 0.38, 0.3)))
	for i in Prestige.TIERS.size():
		var tier: Dictionary = Prestige.TIERS[i]
		var reached := Prestige.stars() >= int(tier.stars)
		_body.add_child(_label("%s  %s · %d ★  →  %s" % ["✦" if reached else "☆", tr(str(tier.name)), int(tier.stars), tr(str(tier.text))], 14,
			Color(0.6, 0.45, 0.12) if reached else Color(0.5, 0.45, 0.4)))
	var list: Array = Prestige.reviews()
	if not list.is_empty():
		_body.add_child(_label(tr("Dernières critiques"), 16, Color(0.36, 0.45, 0.28)))
		for i in range(list.size() - 1, maxi(-1, list.size() - 4), -1):
			var r: Dictionary = list[i]
			_body.add_child(_label("%s  %s\n« %s »" % ["★".repeat(int(r.get("stars", 1))), tr(str(r.get("who", ""))), tr(str(r.get("text", "")))], 13,
				Color(0.3, 0.24, 0.18)))
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	_body.add_child(close)


func _close() -> void:
	_layer.visible = false


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
