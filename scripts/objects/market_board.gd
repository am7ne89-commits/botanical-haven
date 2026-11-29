extends StaticBody3D
## The Daily Market Board (Signage's chalkboard by the counter): a click
## changes the shelf markup (Standard, Artisan +20 %, Rare Collector +45 %).

func interact() -> void:
	var signage := get_node_or_null("/root/Signage")
	if signage:
		signage.cycle_markup()
