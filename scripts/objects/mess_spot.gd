extends StaticBody3D
## A bit of mess in the shop (dead leaves, a smudge on the glass): a click
## cleans it.

signal clicked(spot: Node3D)


func interact() -> void:
	clicked.emit(self)
