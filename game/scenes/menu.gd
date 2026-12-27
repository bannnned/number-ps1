extends Control
## Титульный экран: «НОМЕР» + старт. Первый ввод разблокирует аудио (веб).
## UI строится кодом — надёжнее, чем авторский .tscn для простых экранов.

var _built := false

func _ready() -> void:
	Game.current_location = "menu"
	TestHarness.log_event("scene_entered", {"scene": "menu"})
	_build.call_deferred()

func _build() -> void:
	if _built:
		return
	_built = true
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "Н О М Е Р"
	title.position = Vector2(0, 70)
	title.size = Vector2(320, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	add_child(title)

	var subtitle := Label.new()
	subtitle.text = "вертикальный срез · по мотивам сценария"
	subtitle.position = Vector2(0, 112)
	subtitle.size = Vector2(320, 18)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 8)
	subtitle.add_theme_color_override("font_color", Color(0.45, 0.48, 0.52))
	add_child(subtitle)

	var start := Label.new()
	start.text = "Нажми любую клавишу"
	start.position = Vector2(0, 160)
	start.size = Vector2(320, 18)
	start.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start.add_theme_font_size_override("font_size", 10)
	start.add_theme_color_override("font_color", Color(0.9, 0.9, 0.7))
	add_child(start)

	var controls := Label.new()
	controls.text = "WASD — идти · мышь — смотреть · Tab — телефон\nE — говорить · Shift — бежать"
	controls.position = Vector2(0, 208)
	controls.size = Vector2(320, 28)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_size_override("font_size", 8)
	controls.add_theme_color_override("font_color", Color(0.35, 0.37, 0.4))
	add_child(controls)

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.pressed:
			AudioDirector.start_audio()
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file.call_deferred("res://scenes/l1_party.tscn")
