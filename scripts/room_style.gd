extends Node
## Floor pattern, wallpaper and wall colour of the room, with a soft fade
## when changed.

signal changed

## Names (and wall colours) from data/styles.json. Floors and wallpapers
## are patterns of the floor and wallpaper shaders, in the same order;
## a new wall colour only needs a new entry.
var floor_names: Array = GameData.styles().get("floors", [])
var wallpaper_names: Array = GameData.styles().get("wallpapers", [])
var wall_names: Array = []
var wall_colors: Array = []

@export var floor_material: ShaderMaterial
## Uses wallpaper.gdshader.
@export var wall_material: ShaderMaterial

var floor_index := 0
var wallpaper_index := 0
var wall_index := 0

var _floor_tween: Tween
var _wallpaper_tween: Tween
var _wall_tween: Tween


func _init() -> void:
	for wall in GameData.styles().get("walls", []):
		wall_names.append(wall.name)
		wall_colors.append(wall.color)


func cycle_floor() -> void:
	set_floor(floor_index + 1)


func cycle_wallpaper() -> void:
	set_wallpaper(wallpaper_index + 1)


func cycle_walls() -> void:
	set_walls(wall_index + 1)


func set_floor(index: int, animate := true) -> void:
	index = posmod(index, floor_names.size())
	_floor_tween = _fade_pattern(floor_material, _floor_tween, floor_index, index, animate)
	floor_index = index
	changed.emit()


func set_wallpaper(index: int, animate := true) -> void:
	index = posmod(index, wallpaper_names.size())
	_wallpaper_tween = _fade_pattern(wall_material, _wallpaper_tween, wallpaper_index, index, animate)
	wallpaper_index = index
	changed.emit()


func set_walls(index: int, animate := true) -> void:
	index = posmod(index, wall_names.size())
	wall_index = index
	if wall_material:
		if _wall_tween:
			_wall_tween.kill()
		var target: Color = wall_colors[index]
		if animate:
			var from: Color = wall_material.get_shader_parameter("wall_color")
			_wall_tween = create_tween()
			_wall_tween.tween_method(func(c: Color): wall_material.set_shader_parameter("wall_color", c), from, target, 0.8)
		else:
			wall_material.set_shader_parameter("wall_color", target)
	changed.emit()


func floor_name() -> String:
	return floor_names[floor_index]


func wallpaper_name() -> String:
	return wallpaper_names[wallpaper_index]


func wall_name() -> String:
	return wall_names[wall_index]


## Shaders with pattern / previous_pattern / transition fade between styles.
func _fade_pattern(material: ShaderMaterial, tween: Tween, from: int, to: int, animate: bool) -> Tween:
	if material == null:
		return null
	if tween:
		tween.kill()
	material.set_shader_parameter("previous_pattern", from if animate else to)
	material.set_shader_parameter("pattern", to)
	material.set_shader_parameter("transition", 0.0 if animate else 1.0)
	if not animate:
		return null
	var fade := create_tween()
	fade.tween_method(func(t: float): material.set_shader_parameter("transition", t), 0.0, 1.0, 0.8)
	return fade
