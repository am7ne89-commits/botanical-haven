extends StaticBody3D
## The infusion corner on the counter (Brewing): a click opens the brewing panel.


func interact() -> void:
	Brewing.open()
