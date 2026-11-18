extends Node
## Terrarium (autoload): Custom Terrariums, a quick creative order. A
## customer at the counter asks for a glass terrarium on a theme; on the
## workbench panel the player picks a gravel layer, a moss, two mini plants
## and a finishing touch (crystal or glowing mushroom), watching a live 3D
## preview turn on the bench. The closer it fits the theme (harmony), the
## bigger the tip (CounterCustomers).

const KIT := "res://assets/models/props/terrarium_kit.glb"
const BASE_PRICE := 60
const MAX_TIP := 70

const SLOTS := ["gravel", "moss", "plant_a", "plant_b", "top"]
const OPTIONS := {
	"gravel": {"Gravel_Dark": "Gravier sombre", "Gravel_Sand": "Sable doré", "Gravel_White": "Galets blancs"},
	"moss": {"Moss_Deep": "Mousse profonde", "Moss_Light": "Mousse claire"},
	"plant_a": {"Plant_Fern": "Mini-fougère", "Plant_Cactus": "Mini-cactus", "Plant_Succulent": "Succulente", "Plant_Ivy": "Lierre", "Plant_Moss": "Boule de mousse"},
	"plant_b": {"Plant_Fern": "Mini-fougère", "Plant_Cactus": "Mini-cactus", "Plant_Succulent": "Succulente", "Plant_Ivy": "Lierre", "Plant_Moss": "Boule de mousse"},
	"top": {"Top_Crystal": "Cristal", "Top_Mushroom": "Champignon lumineux", "": "Rien"},
}
const SLOT_NAMES := {"gravel": "Couche de fond", "moss": "Mousse", "plant_a": "Mini-plante 1", "plant_b": "Mini-plante 2", "top": "Touche finale"}
## Theme: what fits each slot.
const THEMES := {
	"foret": {"name": "Forêt brumeuse", "hint": "Sous-bois sombre, fougères et lumière de champignons.",
		"gravel": ["Gravel_Dark"], "moss": ["Moss_Deep"], "plant_a": ["Plant_Fern", "Plant_Ivy", "Plant_Moss"], "plant_b": ["Plant_Fern", "Plant_Ivy", "Plant_Moss"], "top": ["Top_Mushroom"]},
	"desert": {"name": "Désert étoilé", "hint": "Sable chaud, plantes grasses et un éclat d'étoile.",
		"gravel": ["Gravel_Sand"], "moss": ["Moss_Light"], "plant_a": ["Plant_Cactus", "Plant_Succulent"], "plant_b": ["Plant_Cactus", "Plant_Succulent"], "top": ["Top_Crystal"]},
	"lune": {"name": "Jardin de lune", "hint": "Galets pâles, verdure légère et cristal lunaire.",
		"gravel": ["Gravel_White"], "moss": ["Moss_Light"], "plant_a": ["Plant_Succulent", "Plant_Ivy", "Plant_Moss"], "plant_b": ["Plant_Succulent", "Plant_Ivy", "Plant_Moss"], "top": ["Top_Crystal"]},
}
const SPOTS := {"plant_a": Vector3(-0.045, 0, 0.01), "plant_b": Vector3(0.05, 0, -0.015), "top": Vector3(0.0, 0, 0.065)}

var _theme := "foret"
var _choice := {}
var _done: Callable
var _layer: CanvasLayer
var _panel: PanelContainer
var _viewport: SubViewport
var _pivot: Node3D
var _kit: Node3D
var _parts := {}
var _rows: VBoxContainer
var _harmony: Label
var _title: Label


static func random_theme() -> String:
	var ids := THEMES.keys()
	return str(ids[randi() % ids.size()])


static func theme_name(id: String) -> String:
	return TranslationServer.translate(str(THEMES.get(id, {}).get("name", "")))


## Opens the workbench for a theme; `done` gets the harmony (0..1) when delivered.
func open(theme: String, done: Callable) -> void:
	_theme = theme if THEMES.has(theme) else "foret"
	_done = done
	_choice = {"gravel": "Gravel_Dark", "moss": "Moss_Light", "plant_a": "Plant_Moss", "plant_b": "Plant_Succulent", "top": ""}
	_ensure_panel()
	_refresh()
	_panel.visible = true


## 0..1: how well the terrarium fits its theme.
func harmony() -> float:
	var theme: Dictionary = THEMES[_theme]
	var score := 0.0
	for slot in SLOTS:
		if (theme[slot] as Array).has(_choice[slot]):
			score += 1.0
	# Two different mini plants make a livelier scene.
	if _choice.plant_a != _choice.plant_b:
		score += 0.5
	return clampf(score / 5.5, 0.0, 1.0)


func _process(delta: float) -> void:
	if _pivot and _panel and _panel.visible:
		_pivot.rotation.y += delta * 0.6


func _pick(slot: String, id: String) -> void:
	_choice[slot] = id
	Sfx.play("sparkle", -14.0, 1.5)
	_refresh()


func _deliver() -> void:
	_panel.visible = false
	if _done.is_valid():
		_done.call(harmony())


func _refresh() -> void:
	_title.text = tr("Terrarium « %s »") % theme_name(_theme)
	for child in _rows.get_children():
		child.queue_free()
	_rows.add_child(_label(tr(str(THEMES[_theme].hint)), 13, Color(0.45, 0.36, 0.28)))
	for slot in SLOTS:
		_rows.add_child(_label(tr(str(SLOT_NAMES[slot])), 14, Color(0.3, 0.42, 0.28)))
		var line := HFlowContainer.new()
		for id in OPTIONS[slot]:
			var button := Button.new()
			button.text = ("✓ " if _choice[slot] == id else "") + tr(str(OPTIONS[slot][id]))
			button.focus_mode = Control.FOCUS_NONE
			button.disabled = _choice[slot] == id
			button.pressed.connect(_pick.bind(slot, id))
			line.add_child(button)
		_rows.add_child(line)
	var h := harmony()
	var stars := roundi(h * 5.0)
	_harmony.text = tr("Harmonie") + " : " + "★".repeat(stars) + "☆".repeat(5 - stars) + "   ·   " + tr("pourboire estimé : %d $") % roundi(h * MAX_TIP)
	_show_parts()


## The live preview: only the chosen parts, plants moved to their spots.
func _show_parts() -> void:
	if _kit == null:
		return
	for child in _kit.get_children():
		child.visible = String(child.name) == "Glass" or String(child.name) == _choice.gravel or String(child.name) == _choice.moss
	for slot in ["plant_a", "plant_b", "top"]:
		var old: Node3D = _parts.get(slot)
		if is_instance_valid(old):
			old.queue_free()
		_parts.erase(slot)
		var id := str(_choice[slot])
		if id == "":
			continue
		var source := _kit.find_child(id, false, false) as Node3D
		if source == null:
			continue
		var copy := source.duplicate() as Node3D
		copy.visible = true
		copy.position = source.position + SPOTS[slot]
		_kit.add_child(copy)
		_parts[slot] = copy


func _ensure_panel() -> void:
	if _panel and is_instance_valid(_panel):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.94, 0.88, 0.98)
	style.border_color = Color(0.4, 0.58, 0.5)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	_title = _label("", 20, Color(0.3, 0.45, 0.4))
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	# The live 3D preview, in its own little world.
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(300, 300)
	frame.stretch = true
	row.add_child(frame)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.9, 0.93, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 0.98, 0.94)
	env.environment.ambient_light_energy = 0.7
	env.environment.glow_enabled = true
	_viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.2
	_viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 32
	camera.position = Vector3(0, 0.32, 0.9)
	camera.rotation.x = -0.3
	_viewport.add_child(camera)
	# The bench top, modelled in Blender (tools/blender_urban_jungle.py).
	var bench_path := "res://assets/models/props/workbench_top.glb"
	if ResourceLoader.exists(bench_path):
		var bench := (load(bench_path) as PackedScene).instantiate() as Node3D
		bench.position.y = -0.042
		_viewport.add_child(bench)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	if ResourceLoader.exists(KIT):
		_kit = (load(KIT) as PackedScene).instantiate() as Node3D
		_pivot.add_child(_kit)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(340, 0)
	row.add_child(side)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	side.add_child(_rows)
	_harmony = _label("", 15, Color(0.7, 0.52, 0.12))
	column.add_child(_harmony)
	var buttons := HBoxContainer.new()
	var deliver := Button.new()
	deliver.text = tr("Livrer au client")
	deliver.focus_mode = Control.FOCUS_NONE
	deliver.custom_minimum_size = Vector2(200, 36)
	deliver.pressed.connect(_deliver)
	buttons.add_child(deliver)
	var later := Button.new()
	later.text = tr("Plus tard")
	later.focus_mode = Control.FOCUS_NONE
	later.pressed.connect(func(): _panel.visible = false)
	buttons.add_child(later)
	column.add_child(buttons)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 320
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
