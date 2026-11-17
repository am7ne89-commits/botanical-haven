extends StaticBody3D
## Click target along the string lights; clicking toggles them.

var weather: Node


func interact() -> void:
	if weather:
		weather.toggle_garland()
