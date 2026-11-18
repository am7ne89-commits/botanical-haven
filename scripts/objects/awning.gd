extends StaticBody3D
## The balcony's striped awning (Balcony): a click rolls it out (shelter
## from the cold and the rain) or folds it back (full sun).


func interact() -> void:
	UrbanLife.toggle_awning()


func show_state(open: bool, animate: bool) -> void:
	var canvas := find_child("Canvas", true, false) as Node3D
	if canvas == null:
		return
	var target := Vector3.ONE if open else Vector3(1, 0.15, 0.15)
	if animate:
		create_tween().set_trans(Tween.TRANS_BACK).tween_property(canvas, "scale", target, 0.5)
	else:
		canvas.scale = target
