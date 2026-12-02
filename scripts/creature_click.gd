extends StaticBody3D
## The click box of a Menagerie creature: a click shows what it does.


func interact() -> void:
	var creature := get_parent()
	if creature and creature.has_method("describe"):
		creature.describe()
