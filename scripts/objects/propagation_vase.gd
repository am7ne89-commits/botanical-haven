extends StaticBody3D
## A cutting rooting in its vase on the windowsill (Propagation): a click
## opens the propagation panel.


func interact() -> void:
	Propagation.open_vase(self)
