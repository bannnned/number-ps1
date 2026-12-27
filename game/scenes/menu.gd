extends Control
## Титульный экран: «НОМЕР» + старт. Первый ввод разблокирует аудио (веб).

func _ready() -> void:
	Game.current_location = "menu"
	TestHarness.log_event("scene_entered", {"scene": "menu"})

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.pressed:
			AudioDirector.start_audio()
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file.call_deferred("res://scenes/l1_party.tscn")
