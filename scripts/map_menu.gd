extends Control
## The start screen: an old apothecary map, Marauder style, drawn in ink on
## parchment, with three destinations to click:
##   Botanical Haven       straight into the loft
##   Marché des Sorciers   into the loft with the market open on the map
##   Forêt Enchantée       into the loft with the forest open on the map
## (the market and forest are unlocked and used from the in-game map).
## A click fades to black, then loads the shop. "Menu & options" leads to
## the classic title screen (new game, language, settings).

const GAME_SCENE := "res://scenes/main.tscn"
const TITLE_SCENE := "res://scenes/entrance.tscn"
const MARKET_SCENE := "res://scenes/wizards_market.tscn"
const FOREST_SCENE := "res://scenes/enchanted_forest.tscn"
const SAVE_PATH := "user://save_game.json"
const INK := Color(0.33, 0.22, 0.13)
const HAVEN := Vector2(0.26, 0.62)
const FOREST := Vector2(0.72, 0.28)
const MARKET := Vector2(0.75, 0.72)

var _canvas: Control
var _steps := 0
var _hover := ""
var _fade: ColorRect
var _fade_label: Label
var _busy := false
## Every destination is open.
var _forest_open := true
var _market_open := true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_read_save()
	_build()
	var timer := Timer.new()
	timer.wait_time = 0.4
	timer.timeout.connect(func():
		_steps += 1
		_canvas.queue_redraw())
	add_child(timer)
	timer.start()


## Which places are unlocked in the current save (the map shows the rest closed).
func _read_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary and data.get("city_map") is Dictionary:
		_forest_open = true
		_market_open = true


func _go(place: String) -> void:
	if _busy:
		return
	_busy = true
	GameSettings.set_value("start_destination", "" if place == "haven" else place)
	var names := {"haven": "Botanical Haven", "market": tr("Bazar Nocturne"), "forest": tr("Bosquet Murmurant")}
	_fade_label.text = tr("En route vers %s…") % names.get(place, "")
	_fade.visible = true
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.7)
	tween.tween_interval(0.25)
	# An open market: straight into its alley; otherwise the shop, with the
	# map opened there.
	var scene := MARKET_SCENE if place == "market" and _market_open else FOREST_SCENE if place == "forest" and _forest_open else GAME_SCENE
	if scene != GAME_SCENE:
		GameSettings.set_value("start_destination", "")
	tween.tween_callback(func(): get_tree().change_scene_to_file(scene))


func _title() -> void:
	if _busy:
		return
	_busy = true
	var tween := create_tween()
	_fade_label.text = ""
	_fade.visible = true
	tween.tween_property(_fade, "modulate:a", 1.0, 0.5)
	tween.tween_callback(func(): get_tree().change_scene_to_file(TITLE_SCENE))


# --------------------------------------------------------------- drawing ----

func _point(v: Vector2) -> Vector2:
	return v * _canvas.size


func _draw_map() -> void:
	var size := _canvas.size
	var faded := Color(INK, 0.35)
	_canvas.draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(INK, 0.6), false, 2.5)
	_canvas.draw_rect(Rect2(Vector2(18, 18), size - Vector2(36, 36)), Color(INK, 0.3), false, 1.0)
	# Compass rose.
	var compass := _point(Vector2(0.1, 0.18))
	_canvas.draw_arc(compass, 30, 0, TAU, 32, faded, 1.5)
	for i in 8:
		var a := i * TAU / 8.0
		var length := 38.0 if i % 2 == 0 else 22.0
		_canvas.draw_line(compass, compass + Vector2(sin(a), -cos(a)) * length, INK if i % 2 == 0 else faded, 1.5)
	_canvas.draw_string(get_theme_default_font(), compass + Vector2(-6, -44), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	# River and a bridge.
	var river := PackedVector2Array()
	for i in 31:
		var t := i / 30.0
		river.append(_point(Vector2(0.5 + sin(t * 7.0) * 0.045, t)))
	_canvas.draw_polyline(river, Color(0.35, 0.5, 0.6, 0.5), 9.0, true)
	_canvas.draw_polyline(river, Color(0.25, 0.35, 0.45, 0.6), 2.0, true)
	# Dotted paths and wandering footprints.
	for pair in [[HAVEN, FOREST], [HAVEN, MARKET], [FOREST, MARKET]]:
		_dotted(_point(pair[0]), _point(pair[1]))
	var target := FOREST if (_steps / 30) % 2 == 0 else MARKET
	var a := _point(HAVEN)
	var b := _point(target)
	var mid := (a + b) * 0.5 + Vector2(0, -40)
	for k in 5:
		var t := fposmod((_steps - k * 2) / 30.0, 1.0)
		var foot := a.lerp(mid, t).lerp(mid.lerp(b, t), t) + Vector2(0, 6 if (_steps - k) % 2 == 0 else -6)
		_canvas.draw_circle(foot, 4.0 - k * 0.6, Color(INK, 0.75 - k * 0.14))
	# Hills, trees and little houses for texture.
	for spot in [Vector2(0.14, 0.86), Vector2(0.4, 0.14), Vector2(0.9, 0.48), Vector2(0.62, 0.9)]:
		var c := _point(spot)
		_canvas.draw_arc(c, 22, PI, TAU, 12, faded, 1.5)
		_canvas.draw_arc(c + Vector2(26, 6), 16, PI, TAU, 12, faded, 1.5)
	# The three destinations.
	_draw_haven(_point(HAVEN))
	_draw_forest(_point(FOREST))
	_draw_market(_point(MARKET))
	var hover_at: Variant = {"haven": HAVEN, "forest": FOREST, "market": MARKET}.get(_hover)
	if hover_at != null:
		_canvas.draw_arc(_point(hover_at), 70, 0, TAU, 48, Color(0.7, 0.2, 0.15, 0.75), 3.0)


func _dotted(a: Vector2, b: Vector2) -> void:
	var mid := (a + b) * 0.5 + Vector2(0, -40)
	var last := a
	for i in range(1, 31):
		var t := i / 30.0
		var point := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		if i % 2 == 0:
			_canvas.draw_line(last, point, Color(INK, 0.4), 2.5)
		last = point


func _label(at: Vector2, title: String, subtitle: String) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_canvas.draw_string(font, at - Vector2(w * 0.5, 0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	var w2 := font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_canvas.draw_string(font, at + Vector2(-w2 * 0.5, 20), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, 0.7))


func _draw_haven(at: Vector2) -> void:
	var walls := PackedVector2Array([at + Vector2(-40, 0), at + Vector2(40, 0), at + Vector2(40, 36), at + Vector2(-40, 36)])
	_canvas.draw_colored_polygon(walls, Color(0.95, 0.88, 0.72))
	_canvas.draw_polyline(walls + PackedVector2Array([walls[0]]), INK, 2.5)
	var roof := PackedVector2Array([at + Vector2(-48, 0), at + Vector2(0, -36), at + Vector2(48, 0)])
	_canvas.draw_colored_polygon(roof, Color(0.75, 0.88, 0.92, 0.9))
	_canvas.draw_polyline(roof + PackedVector2Array([roof[0]]), INK, 2.5)
	_canvas.draw_line(at + Vector2(0, -36), at + Vector2(0, 0), Color(INK, 0.5), 1.5)
	_canvas.draw_rect(Rect2(at + Vector2(-8, 14), Vector2(16, 22)), INK, false, 2.0)
	_canvas.draw_circle(at + Vector2(-26, 14), 5, Color(0.42, 0.62, 0.38))
	_canvas.draw_circle(at + Vector2(26, 14), 5, Color(0.42, 0.62, 0.38))
	_label(at + Vector2(0, 62), tr("Clinique de l'apothicaire"), tr("Consultations et serre"))


func _draw_forest(at: Vector2) -> void:
	for offset in [Vector2(-30, 8), Vector2(0, -8), Vector2(30, 8), Vector2(-14, 24), Vector2(16, 24)]:
		var c: Vector2 = at + offset
		var tree := PackedVector2Array([c + Vector2(-15, 16), c + Vector2(0, -22), c + Vector2(15, 16)])
		_canvas.draw_colored_polygon(tree, Color(0.36, 0.52, 0.32, 0.95 if _forest_open else 0.5))
		_canvas.draw_polyline(tree + PackedVector2Array([tree[0]]), INK, 2.0)
	_canvas.draw_circle(at + Vector2(-4, 40), 5, Color(0.5, 0.9, 1.0))
	_label(at + Vector2(0, 68), tr("Bosquet Murmurant"), tr("Herbes médicinales fraîches") if _forest_open else tr("À débloquer dans la boutique"))


func _draw_market(at: Vector2) -> void:
	var colors := [Color(0.72, 0.64, 0.81), Color(0.95, 0.78, 0.38), Color(0.61, 0.69, 0.57)]
	for i in 3:
		var c := at + Vector2(-34 + i * 34, 0)
		var awning := PackedVector2Array([c + Vector2(-16, -8), c + Vector2(16, -8), c + Vector2(18, 6), c + Vector2(-18, 6)])
		_canvas.draw_colored_polygon(awning, Color(colors[i], 0.95 if _market_open else 0.5))
		_canvas.draw_polyline(awning + PackedVector2Array([awning[0]]), INK, 2.0)
		_canvas.draw_line(c + Vector2(-15, 6), c + Vector2(-15, 26), INK, 2.0)
		_canvas.draw_line(c + Vector2(15, 6), c + Vector2(15, 26), INK, 2.0)
	_label(at + Vector2(0, 56), tr("Bazar Nocturne"), tr("Extraits et améliorations") if _market_open else tr("À débloquer dans la boutique"))


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var place := _place_at(event.position)
		if place != _hover:
			_hover = place
			_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if place != "" else Control.CURSOR_ARROW
			_canvas.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var place := _place_at(event.position)
		if place != "":
			_go(place)


func _place_at(pos: Vector2) -> String:
	var local := pos / _canvas.size
	for entry in [["haven", HAVEN], ["forest", FOREST], ["market", MARKET]]:
		var d: Vector2 = (local - entry[1]) * _canvas.size
		if d.length() < 80.0:
			return entry[0]
	return ""


# ------------------------------------------------------------------- UI ----

func _build() -> void:
	var desk := ColorRect.new()
	desk.color = Color(0.2, 0.13, 0.09)
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(desk)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var paper_panel := PanelContainer.new()
	var paper := StyleBoxTexture.new()
	var grain := NoiseTexture2D.new()
	grain.width = 512
	grain.height = 512
	grain.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.008
	noise.fractal_octaves = 5
	grain.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.76, 0.63, 0.43))
	ramp.set_color(1, Color(0.96, 0.89, 0.72))
	grain.color_ramp = ramp
	paper.texture = grain
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.set_content_margin_all(24)
	paper_panel.add_theme_stylebox_override("panel", paper)
	margin.add_child(paper_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	paper_panel.add_child(column)
	var title := Label.new()
	title.text = "Botanical Haven"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", INK)
	column.add_child(title)
	var motto := Label.new()
	motto.text = tr("« Je jure solennellement que mes intentions sont botaniques. »")
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.add_theme_font_size_override("font_size", 15)
	motto.add_theme_color_override("font_color", Color(INK, 0.7))
	column.add_child(motto)
	_canvas = Control.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.resized.connect(_canvas.queue_redraw)
	column.add_child(_canvas)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var hint := Label.new()
	hint.text = tr("Clique sur un lieu pour t'y rendre.")
	hint.add_theme_color_override("font_color", Color(INK, 0.75))
	row.add_child(hint)
	var options := Button.new()
	options.text = tr("Menu et options")
	options.focus_mode = Control.FOCUS_NONE
	options.pressed.connect(_title)
	row.add_child(options)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.02)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade.visible = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fade)
	_fade_label = Label.new()
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.add_theme_font_size_override("font_size", 26)
	_fade_label.add_theme_color_override("font_color", Color(0.96, 0.89, 0.72))
	_fade.add_child(_fade_label)
