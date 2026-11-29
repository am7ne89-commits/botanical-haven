extends Control
## The alembic's tactile heat-balancing mini-game (CopperAlembic): a brass
## thermometer on parchment. Hold the left mouse button (or Space) to stoke
## the burner, release to let it cool: the flame needle has weight (it
## speeds up and drifts), and the golden zone slowly wanders. Keep the
## needle inside the gold for SECONDS: PURE_SHARE of the time or more brews
## a Pure-Grade Elixir (twice the value, a glowing aura).
##   HeatGauge.run(host, func(pure: bool, score: float): ...)
## Full screen while it runs, so the clicks do not reach the shop.

const SECONDS := 3.0
const READY := 0.8
const PURE_SHARE := 0.6
const ZONE := 0.22
const GOLD := Color("#D9A441")
const BRASS := Color("#B5894C")
const INK := Color("#2B2620")
const SAGE := Color("#3E6B48")

var _done: Callable
var _heat := 0.15
var _speed := 0.0
var _zone := 0.5
var _time := -READY
var _inside := 0.0
var _finished := false
var _bar: Control
var _hint: Label
var _score_label: Label


static func run(host: Node, done: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	host.get_tree().root.add_child(layer)
	var gauge = (load("res://scripts/heat_gauge.gd") as GDScript).new()
	gauge.set("_done", done)
	layer.add_child(gauge)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/botanical_theme.tres")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0.08, 0.06, 0.04, 0.35)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("⚗ Équilibre la flamme de l'alambic")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", SAGE)
	column.add_child(title)
	_hint = Label.new()
	_hint.text = tr("Maintiens le clic (ou Espace) pour chauffer, relâche pour refroidir.\nGarde l'aiguille dans la zone dorée !")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_color", INK)
	column.add_child(_hint)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(420, 56)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	column.add_child(_bar)
	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 17)
	_score_label.add_theme_color_override("font_color", INK)
	column.add_child(_score_label)
	Sfx.play("clink", -8.0)


func _process(delta: float) -> void:
	if _finished:
		return
	_time += delta
	var stoking := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)
	if _time >= 0.0:
		# The flame has weight: it gathers speed, and overshoots.
		_speed = clampf(_speed + (1.6 if stoking else -1.4) * delta, -0.9, 0.9)
		_heat = clampf(_heat + _speed * delta, 0.0, 1.0)
		if _heat <= 0.0 or _heat >= 1.0:
			_speed *= -0.3
		_zone = 0.5 + 0.22 * sin(_time * 1.7) + 0.06 * sin(_time * 4.3)
		if absf(_heat - _zone) <= ZONE * 0.5:
			_inside += delta
		_score_label.text = tr("Pureté : %d %%") % roundi(_inside / SECONDS * 100.0)
		if _time >= SECONDS:
			_finish()
	else:
		_score_label.text = tr("Prêt… %d") % ceili(-_time / READY * 3.0)
	_bar.queue_redraw()


func _draw_bar() -> void:
	var area := _bar.size
	var track := Rect2(Vector2(10, 18), Vector2(area.x - 20, 20))
	_bar.draw_rect(track, Color(0.93, 0.88, 0.78))
	_bar.draw_rect(track, BRASS, false, 2.0)
	# Cold blue on the left to ember red on the right.
	for i in 24:
		var u := i / 24.0
		var cell := Rect2(track.position + Vector2(track.size.x * u, 3), Vector2(track.size.x / 24.0, track.size.y - 6))
		_bar.draw_rect(cell, Color(0.35, 0.55, 0.8).lerp(Color(0.85, 0.3, 0.15), u) * Color(1, 1, 1, 0.35))
	var zone := Rect2(track.position + Vector2(track.size.x * (_zone - ZONE * 0.5), -2), Vector2(track.size.x * ZONE, track.size.y + 4))
	_bar.draw_rect(zone, Color(GOLD, 0.75))
	_bar.draw_rect(zone, GOLD.darkened(0.3), false, 2.0)
	var x := track.position.x + track.size.x * _heat
	var good := absf(_heat - _zone) <= ZONE * 0.5
	var needle := SAGE if good else Color(0.6, 0.2, 0.12)
	_bar.draw_line(Vector2(x, 6), Vector2(x, 50), needle, 4.0)
	_bar.draw_circle(Vector2(x, 8), 6.0, needle)
	_bar.draw_circle(Vector2(x, 8), 3.0, Color(1.0, 0.85, 0.4))


func _finish() -> void:
	_finished = true
	var score := clampf(_inside / SECONDS, 0.0, 1.0)
	var pure := score >= PURE_SHARE
	_hint.text = tr("✦ Qualité Pure ! Valeur ×2 et aura lumineuse.") if pure else tr("Distillation ordinaire : la flamme a vacillé.")
	_hint.add_theme_color_override("font_color", GOLD.darkened(0.25) if pure else INK)
	Sfx.play("chord" if pure else "clink", -6.0)
	var tween := create_tween()
	tween.tween_interval(1.1)
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(func():
		if _done.is_valid():
			_done.call(pure, score)
		get_parent().queue_free())
