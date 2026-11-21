extends PanelContainer
## The catalogue: a cozy parchment drawer on the left edge of the screen
## (280 px wide, #F3E9D8 parchment, #896860 wood border), so the middle and
## the right of the room stay open while decorating.
##   - a "Catalogue" tab on the drawer's edge slides it open or closed
##   - four category tabs in a 2 x 2 grid (Plantes, Décor, Meubles,
##     Structures; potions and vials are in Décor)
##   - an info box: the hovered item's name, rarity and price (no floating
##     tooltip over the tabs)
##   - a scrollable 2-column grid of item cards: the icon on top, a separate
##     price pill underneath (price, stock "x2", or lock "🔒2★")
##   - care and edit tools at the bottom: Water, Prune, Rotate, Sell, and a
##     second row with the other care tools
## Press a card and drag into the room to place it (from stock, or bought);
## drop it back over the drawer to put it away (cancel area). Texts follow
## the language live (I18n).

const WIDTH := 280.0
const TOP := 170.0
const PARCHMENT := Color("#F3E9D8")
const WOOD := Color("#896860")
const INK := Color(0.33, 0.22, 0.13)
## [label (French source), id]. "furniture" and "decor" split the catalogue's
## decoration by kind; potions and vials join the decoration.
const CATEGORIES := [["Plantes", "plant"], ["Décor", "decor"], ["Meubles", "furniture"], ["Structures", "structure"]]
## Selling something placed gives back this share of its price.
const SELL_SHARE := 0.5

@export var controller: Node3D
@export var economy: Node
@export var watering_icon: Texture2D
@export var prune_icon: Texture2D
@export var mist_icon: Texture2D
@export var wipe_icon: Texture2D
@export var spray_icon: Texture2D
@export var paint_icon: Texture2D
@export var fertilizer_icon: Texture2D
@export var columns := 2
@export var camera: Camera3D

var _grid: GridContainer
var _slots := []
var _category := "plant"
var _tool_buttons := {}
var _toggle: Button
var _info_name: Label
var _info_detail: Label
## Closed at start: opening the catalogue turns the decoration mode on
## (DecorateMode), closing it locks the room again.
var _open := false
var _slide: Tween
## Where the drawer starts: under the top bar and "You are here" (HudLayout
## moves it down when the bar wraps into more rows, as in French).
var _top := TOP


func _ready() -> void:
	add_to_group("hud_drawer")
	_place()
	_build_layout()
	for item in Catalog.items():
		# Hidden items stay out of the catalogue, except hybrids (shown when owned).
		if item.get("hidden", false) and item.id != "hybrid":
			continue
		_slots.append({"item": item, "button": _make_card(item)})
	_show_category("plant")
	if economy:
		economy.stock_changed.connect(_refresh_badges)
		economy.mode_changed.connect(func(_on): _refresh_badges())
		economy.money_changed.connect(func(_a, _d): _refresh_badges())
		economy.stars_increased.connect(func(_s): _refresh_badges())
	_refresh_badges()
	_build_toggle.call_deferred()
	get_viewport().size_changed.connect(_place)
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(_code: String): _refresh_texts.call_deferred())


## Anchored to the left edge, from under the top bar to the bottom.
func _place() -> void:
	set_anchors_preset(Control.PRESET_LEFT_WIDE)
	offset_top = _top
	offset_bottom = -16.0
	custom_minimum_size = Vector2(WIDTH, 0)
	offset_left = 0.0 if _open else -WIDTH
	offset_right = offset_left + WIDTH
	if _toggle:
		_toggle.position = Vector2(offset_left + WIDTH - 2.0, _top + 12.0)


func _style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PARCHMENT
	style.border_color = WOOD
	style.border_width_right = 4
	style.border_width_top = 4
	style.border_width_bottom = 4
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_right = 14
	style.set_content_margin_all(12)
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 10
	return style


# ---------------------------------------------------------------- drawer ----

## The tab on the drawer's edge (outside it, so it stays visible closed).
func _build_toggle() -> void:
	_toggle = Button.new()
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.custom_minimum_size = Vector2(112, 36)
	var style := StyleBoxFlat.new()
	style.bg_color = PARCHMENT
	style.border_color = WOOD
	style.set_border_width_all(3)
	style.border_width_left = 0
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.set_content_margin_all(4)
	for state in ["normal", "hover", "pressed"]:
		var s := style.duplicate() as StyleBoxFlat
		if state == "hover":
			s.bg_color = PARCHMENT.lightened(0.15)
		_toggle.add_theme_stylebox_override(state, s)
	_toggle.add_theme_color_override("font_color", INK)
	_toggle.add_theme_color_override("font_hover_color", INK)
	_toggle.pressed.connect(toggle)
	get_parent().add_child(_toggle)
	_refresh_texts()
	_place()


## Slides the drawer open or closed.
func toggle() -> void:
	_open = not _open
	Sfx.play("parchment", -10.0)
	if _slide:
		_slide.kill()
	var target := 0.0 if _open else -WIDTH
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_method(_set_offset, offset_left, target, 0.3)
	_refresh_texts()
	var decorate := get_tree().get_first_node_in_group("decorate_mode")
	if decorate:
		decorate.set_active(_open)


func _set_offset(left: float) -> void:
	offset_left = left
	offset_right = left + WIDTH
	if _toggle:
		_toggle.position = Vector2(left + WIDTH - 2.0, _top + 12.0)


## Called by HudLayout with the first free height under the top HUD.
func set_top(y: float) -> void:
	if absf(y - _top) < 1.0:
		return
	_top = y
	offset_top = _top
	if _toggle:
		_toggle.position.y = _top + 12.0


func is_open() -> bool:
	return _open


func _refresh_texts() -> void:
	if _toggle:
		_toggle.text = ("◀  " + tr("Catalogue")) if _open else (tr("Catalogue") + "  ▶")
		_toggle.add_theme_font_size_override("font_size", 14)
	if _info_name and _info_name.get_meta("item_id", "") == "":
		_show_info({})


# ---------------------------------------------------------------- layout ----

## Tabs on top, the info box, the scrolling grid of cards, the tools.
func _build_layout() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_stylebox_override("panel", _style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var tabs := GridContainer.new()
	tabs.columns = 2
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	var group := ButtonGroup.new()
	for entry in CATEGORIES:
		var tab := Button.new()
		tab.text = entry[0]
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = entry[1] == _category
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(0, 32)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.clip_text = true
		tab.pressed.connect(_show_category.bind(entry[1]))
		tabs.add_child(tab)
	column.add_child(tabs)
	# The info box: name and rarity of the item under the mouse.
	var info := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1.0, 0.98, 0.93)
	box.border_color = WOOD.lightened(0.25)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(8)
	info.add_theme_stylebox_override("panel", box)
	info.custom_minimum_size = Vector2(0, 58)
	var info_column := VBoxContainer.new()
	info_column.add_theme_constant_override("separation", 2)
	info.add_child(info_column)
	_info_name = Label.new()
	_info_name.add_theme_font_size_override("font_size", 15)
	_info_name.add_theme_color_override("font_color", INK)
	_info_name.clip_text = true
	_info_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_column.add_child(_info_name)
	_info_detail = Label.new()
	_info_detail.add_theme_font_size_override("font_size", 12)
	_info_detail.add_theme_color_override("font_color", WOOD.darkened(0.2))
	_info_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_column.add_child(_info_detail)
	column.add_child(info)
	_show_info({})
	# The cards.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	# The tools: water, prune, rotate, sell; then the other care tools.
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	column.add_child(tools)
	_tool(tools, "water", "Arrosoir", watering_icon)
	_tool(tools, "prune", "Sécateur", prune_icon)
	_action(tools, "⟳", "Tourner l'objet sélectionné", _rotate_selected)
	_action(tools, "$", "Vendre l'objet sélectionné (moitié du prix)", _sell_selected)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 6)
	column.add_child(more)
	_tool(more, "mist", "Brumisateur", mist_icon)
	_tool(more, "wipe", "Chiffon (poussière)", wipe_icon)
	_tool(more, "spray", "Spray bio (pucerons)", spray_icon)
	_tool(more, "paint", "Pinceau : couleurs et finitions", paint_icon)
	_tool(more, "fertilize", "Engrais : repousse et plantes ravivées", fertilizer_icon)
	if controller:
		controller.tool_changed.connect(_on_tool_changed)


func _tool(row: Control, id: String, hint: String, icon: Texture2D) -> void:
	var button := Button.new()
	button.tooltip_text = hint
	button.icon = icon
	button.expand_icon = true
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(40, 36)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggled.connect(_on_tool_toggled.bind(id))
	row.add_child(button)
	_tool_buttons[id] = button


func _action(row: Control, text: String, hint: String, callable: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(40, 36)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(callable)
	row.add_child(button)


# ----------------------------------------------------------------- cards ----

## A card: the icon on top, a price pill under it (never over the icon).
func _make_card(item: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(118, 104)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_DRAG
	button.button_down.connect(_on_slot_pressed.bind(item))
	button.mouse_entered.connect(_show_info.bind(item))
	button.mouse_exited.connect(_show_info.bind({}))
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 6
	column.offset_right = -6
	column.offset_top = 6
	column.offset_bottom = -6
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	var icon := TextureRect.new()
	icon.texture = load(item.icon) if ResourceLoader.exists(str(item.get("icon", ""))) else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(icon)
	var pill := PanelContainer.new()
	pill.name = "Pill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(1.0, 0.97, 0.9)
	pill_style.border_color = WOOD.lightened(0.2)
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(9)
	pill_style.content_margin_left = 8
	pill_style.content_margin_right = 8
	pill_style.content_margin_top = 1
	pill_style.content_margin_bottom = 1
	pill.add_theme_stylebox_override("panel", pill_style)
	column.add_child(pill)
	var badge := Label.new()
	badge.name = "Badge"
	badge.add_theme_font_size_override("font_size", 12)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(badge)
	_grid.add_child(button)
	return button


func _badge_of(button: Button) -> Label:
	return button.find_child("Badge", true, false) as Label


func _refresh_badges() -> void:
	_show_category(_category)
	for slot in _slots:
		var badge := _badge_of(slot.button)
		var item: Dictionary = slot.item
		var owned: int = economy.stock_of(item.id) if economy else 0
		if int(item.get("price", 0)) <= 0:
			# Earned, not bought (trophies, hybrids).
			badge.text = tr("Récompense")
			badge.add_theme_color_override("font_color", Color(0.55, 0.42, 0.2))
		elif economy and economy.sandbox:
			# Creative mode places for free, but the real price is shown.
			badge.text = "%d $" % item.price
			badge.add_theme_color_override("font_color", Color(0.3, 0.5, 0.3))
		elif owned == 0 and economy and economy.is_locked(item):
			badge.text = "🔒%d★" % economy.required_stars(item)
			badge.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
		elif owned > 0:
			badge.text = "x%d" % owned
			badge.add_theme_color_override("font_color", Color(0.3, 0.5, 0.3))
		else:
			badge.text = "%d $" % item.price
			var affordable: bool = economy == null or economy.can_afford(item.price)
			badge.add_theme_color_override("font_color", Color(0.45, 0.32, 0.12) if affordable else Color(0.75, 0.35, 0.3))


## Which tab an item belongs to.
static func tab_of(item: Dictionary) -> String:
	var category := str(item.get("category", ""))
	if category == "decor":
		return "furniture" if str(item.get("rarity", "")) == "Mobilier" else "decor"
	if category == "potion":
		return "decor"
	return category


func _show_category(category: String) -> void:
	_category = category
	for slot in _slots:
		slot.button.visible = tab_of(slot.item) == category and _owned_if_hybrid(slot.item) and _in_reach(slot.item)


## Day one shows a short, clear shop: what can be bought now and, as a
## teaser, the next star's items (locked). Further tiers stay out of the
## list until the reputation gets near them; owned items always show.
func _in_reach(item: Dictionary) -> bool:
	if economy == null or economy.sandbox or economy.stock_of(item.id) > 0:
		return true
	return economy.required_stars(item) <= int(economy.best_stars) + 1


func _owned_if_hybrid(item: Dictionary) -> bool:
	return item.id != "hybrid" or (economy != null and economy.stock_of("hybrid") > 0)


## The info box: the hovered item, or a hint.
func _show_info(item: Dictionary) -> void:
	if _info_name == null:
		return
	if item.is_empty():
		_info_name.set_meta("item_id", "")
		_info_name.text = tr("Catalogue")
		_info_detail.text = tr("Survole un objet pour voir son nom, puis fais-le glisser dans la pièce.")
		return
	_info_name.set_meta("item_id", str(item.id))
	_info_name.text = tr(str(item.name))
	var details := [tr(str(item.get("rarity", "")))] if str(item.get("rarity", "")) != "" else []
	var owned: int = economy.stock_of(item.id) if economy else 0
	if owned > 0:
		details.append(tr("En stock : %d") % owned)
	elif economy and economy.is_locked(item):
		details.append(tr("Réservé aux jardineries %d★ : améliore ta réputation !") % economy.required_stars(item))
	else:
		details.append("%d $" % int(item.price))
	_info_detail.text = "  ·  ".join(details)


func _on_slot_pressed(item: Dictionary) -> void:
	if controller == null:
		return
	var how := "stock"
	if item.id == "hybrid":
		# Hybrids only come from the inventory, each with its own recipe.
		if economy == null or economy.stock_of("hybrid") <= 0:
			return
		economy.stock["hybrid"] = economy.stock_of("hybrid") - 1
		economy.stock_changed.emit()
	elif economy:
		how = economy.take(item.id)
		if how.is_empty():
			return
	var object: Node3D = controller.start_spawn_drag(load(item.scene))
	if object and item.id == "hybrid" and economy:
		var recipe: Dictionary = economy.take_hybrid()
		if not recipe.is_empty():
			object.set_state(recipe)
	if object == null:
		# Couldn't start the drag: give it straight back.
		if economy:
			if how == "bought":
				economy.add_money(item.price)
			elif how == "stock":
				economy.stock[item.id] = economy.stock_of(item.id) + 1
				economy.stock_changed.emit()
		return
	if how == "bought":
		object.set_meta("fresh_purchase", true)
	if item.category == "plant":
		object.set_meta("fresh_from_shop", true)


# ----------------------------------------------------------------- tools ----

func _on_tool_toggled(on: bool, tool: String) -> void:
	if controller:
		if on:
			controller.tool = tool
		elif controller.tool == tool:
			controller.tool = ""


func _on_tool_changed(tool: String) -> void:
	for key in _tool_buttons:
		_tool_buttons[key].set_pressed_no_signal(key == tool)


func _selected() -> Node3D:
	var object = controller.get("selected") if controller else null
	return object if object is Node3D and is_instance_valid(object) else null


func _rotate_selected() -> void:
	var object := _selected()
	if object:
		controller.rotate_object(object, false)


## Sells the selected object for half its price (it leaves the room and the
## inventory; anything standing on it goes back to the inventory).
func _sell_selected() -> void:
	var object := _selected()
	if object == null or economy == null:
		return
	var item := Catalog.by_scene(object.scene_file_path)
	if item.is_empty():
		return
	var refund := int(round(int(item.get("price", 0)) * SELL_SHARE))
	# A cared-for or rare plant (repotted, a Variegata...) sells for more.
	if Catalog.is_plant(object):
		var stats := RoomState.plant(object)
		refund = int(round(refund * (1.0 + float(stats.get("value_bonus", 0.0)) + PotWorkshop.bonus(stats) + SoilMixes.value(stats))))
	controller.remove_object(object)
	if economy.stock_of(item.id) > 0:
		economy.stock[item.id] = economy.stock_of(item.id) - 1
		economy.stock_changed.emit()
	if not economy.sandbox:
		economy.add_money(refund)
	Sfx.play("coin", -4.0)
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false)
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Vendu : %s · +%d $") % [tr(str(item.name)), refund])
