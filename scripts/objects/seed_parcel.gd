extends StaticBody3D
## The courier's parcel by the door (Courier): a click opens it.


func interact() -> void:
	Courier.open_parcel()
