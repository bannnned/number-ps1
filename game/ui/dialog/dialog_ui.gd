extends CanvasLayer
## UI диалогов: нижняя панель (Скайрим-стиль) — имя, текст, пронумерованные
## варианты. Пока активен диалог — курсор свободен, мир работает, игрок стоит.

var _box: Panel
var _name_label: Label
var _text_label: Label
var _options: VBoxContainer
var _prompt: Label

func _ready() -> void:
	layer = 25
	_build()
	visible = false

	Dialog.line_shown.connect(_on_line)
	Dialog.choices_shown.connect(_on_choices)
	Dialog.dialog_ended.connect(_on_end)
	Dialog.prompt_changed.connect(_on_prompt)

func _build() -> void:
	_box = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.88)
	style.border_color = Color(0.5, 0.55, 0.6, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_box.add_theme_stylebox_override("panel", style)
	_box.position = Vector2(4, 158)
	_box.size = Vector2(312, 78)
	add_child(_box)

	_name_label = Label.new()
	_name_label.position = Vector2(6, 3)
	_name_label.add_theme_font_size_override("font_size", 10)
	_name_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_box.add_child(_name_label)

	_text_label = Label.new()
	_text_label.position = Vector2(6, 16)
	_text_label.size = Vector2(300, 22)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 9)
	_box.add_child(_text_label)

	_options = VBoxContainer.new()
	_options.position = Vector2(6, 40)
	_options.size = Vector2(300, 36)
	_options.add_theme_constant_override("separation", 1)
	_box.add_child(_options)

	_prompt = Label.new()
	_prompt.text = ""
	_prompt.position = Vector2(96, 226)
	_prompt.add_theme_font_size_override("font_size", 9)
	_prompt.add_theme_color_override("font_color", Color(1, 1, 0.8))
	add_child(_prompt)

func _on_line(npc_name: String, text: String) -> void:
	visible = true
	_name_label.text = npc_name
	_text_label.text = text
	for c in _options.get_children():
		c.queue_free()
	_options.position.y = 40

func _on_choices(choices: Array) -> void:
	for c in _options.get_children():
		c.queue_free()
	if choices.is_empty():
		_options.position.y = 40
		return
	# Курсор для тыканья вариантов; игрок в этот момент заморожен.
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_options.position.y = 40
	var i := 0
	for choice in choices:
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, str(choice)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 9)
		b.custom_minimum_size = Vector2(300, 14)
		var idx := i
		b.pressed.connect(_pick.bind(idx))
		_options.add_child(b)
		i += 1

func _pick(idx: int) -> void:
	for c in _options.get_children():
		c.queue_free()
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Dialog.choice_made.emit(idx)

func _on_end() -> void:
	visible = false
	for c in _options.get_children():
		c.queue_free()
	if not TestHarness.test_mode and not Phone.is_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_prompt(text: String) -> void:
	_prompt.text = text

func _unhandled_input(event: InputEvent) -> void:
	# Выбор варианта клавишами 1..9.
	if not visible or Dialog.choices_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key >= KEY_1 and key <= KEY_9:
			var idx: int = key - KEY_1
			if idx < _options.get_child_count():
				get_viewport().set_input_as_handled()
				_pick(idx)
