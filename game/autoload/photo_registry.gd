extends Node
## Реестр фотографий. Функциональные фото хранят Transform3D камеры съёмки
## для механики «найди точку съёмки». M0 — заглушка.

## id -> { "transform": Transform3D, "location": String, "identified": bool, "functional": bool }
var photos := {}

func register(id: String, data: Dictionary) -> void:
	photos[id] = data

func get_photo(id: String) -> Dictionary:
	return photos.get(id, {})
