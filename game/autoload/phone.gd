extends Node
## Телефон: push-события, галерея, чаты. M0 — заглушка.

signal push_received(photo_id: String)

var gallery: Array[String] = []

func push_photo(photo_id: String) -> void:
	gallery.append(photo_id)
	push_received.emit(photo_id)
	TestHarness.log_event("phone_push", {"photo": photo_id})
