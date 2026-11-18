extends StaticBody3D
## The vintage instant camera on the counter: a click opens the photo mode.


func interact() -> void:
	PhotoStudio.enter()
