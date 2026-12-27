extends Node
## Телефон: данные (галерея, чаты, выборы) + события. UI — ui/phone/phone_ui.gd.

signal push_received(photo_id: String)
signal chat_updated(thread_id: String)
signal choice_sent(thread_id: String, index: int)
signal phone_opened
signal phone_closed

var gallery: Array[String] = []
var threads: Dictionary = {}
var is_open := false
var unread_pushes := 0

func _ready() -> void:
	threads["friend"] = {"name": "Друг", "messages": [], "choices": []}
	threads["unknown"] = {"name": "Неизвестный аккаунт", "messages": [], "choices": []}
	add_child(preload("res://ui/phone/phone_ui.gd").new())

func push_photo(photo_id: String, thread_id: String = "unknown") -> void:
	gallery.append(photo_id)
	unread_pushes += 1
	add_message(thread_id, "them", "[фото]")
	push_received.emit(photo_id)
	TestHarness.log_event("phone_push", {"photo": photo_id, "thread": thread_id})

func add_message(thread_id: String, sender: String, text: String) -> void:
	if not threads.has(thread_id):
		threads[thread_id] = {"name": thread_id, "messages": [], "choices": []}
	threads[thread_id]["messages"].append({"from": sender, "text": text})
	chat_updated.emit(thread_id)

func set_choices(thread_id: String, choices: Array) -> void:
	if threads.has(thread_id):
		threads[thread_id]["choices"] = choices
		chat_updated.emit(thread_id)

func mark_read() -> void:
	unread_pushes = 0

func reset_run() -> void:
	gallery.clear()
	threads.clear()
	threads["friend"] = {"name": "Друг", "messages": [], "choices": []}
	threads["unknown"] = {"name": "Неизвестный аккаунт", "messages": [], "choices": []}
	unread_pushes = 0
	is_open = false

func toggle() -> void:
	is_open = not is_open
	if is_open:
		mark_read()
		phone_opened.emit()
	else:
		phone_closed.emit()
	TestHarness.log_event("phone_toggle", {"open": is_open})
