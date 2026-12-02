extends StaticBody3D
## A clickable piece of the garage (the truck, the manifest desk).

var action: Callable


func interact() -> void:
	if action.is_valid():
		action.call()
