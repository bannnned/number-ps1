extends CanvasLayer
## UI диалогов: панель у нижнего края с авторазмером (всегда влезает),
## имя, текст, пронумерованные варианты. Клавиши 1..9 и мышь.

var _box: PanelContainer
var _name_label: Label
var _text_label: Label
var _options: VBoxContainer
var _prompt: Label

func _ready() -> void:
	layer = 25
	_build()
	_box.visible = false

	Dialog.line_shown.connect(_on_line)
	Dialog.choices_shown.connect(_on_choices)
	Dialog.dialog_ended.connect(_on_end)
	Dialog.prompt_changed.connect(_on_prompt)

func _build() -> void:
	_box = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.9)
	style.border_color = Color(0.5, 0.55, 0.6, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 5
	_box.add_theme_stylebox_override("panel", style)
	# Нижний широкий край: панель растёт вверх от контента.
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.anchor_left = 0.0125
	_box.anchor_right = 0.9875
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -4
	add_child(_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_box.add_child(vbox)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 10)
	_name_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	vbox.add_child(_name_label)

	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 9)
	vbox.add_child(_text_label)

	var hint := Label.new()
	hint.text = "пробел — далее"
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.4, 0.43, 0.48))
	vbox.add_child(hint)

	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 1)
	vbox.add_child(_options)

	_prompt = Label.new()
	_prompt.text = ""
	_prompt.position = Vector2(130, 220)
	_prompt.add_theme_font_size_override("font_size", 9)
	_prompt.add_theme_color_override("font_color", Color(1, 1, 0.8))
	add_child(_prompt)

func _on_line(npc_name: String, text: String) -> void:
	_box.visible = true
	_name_label.text = npc_name
	_text_label.text = text
	_clear_options()

func _clear_options() -> void:
	for c in _options.get_children():
		c.queue_free()

func _on_choices(choices: Array) -> void:
	_clear_options()
	if choices.is_empty():
		return
	# Курсор для тыканья вариантов; игрок в этот момент заморожен.
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var i := 0
	for choice in choices:
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, str(choice)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 9)
		b.add_theme_stylebox_override("normal", StyleBoxFlat.new())
		b.add_theme_stylebox_override("hover", _hover_style())
		b.add_theme_stylebox_override("pressed", _hover_style())
		b.clip_text = false
		var idx := i
		b.pressed.connect(_pick.bind(idx))
		_options.add_child(b)
		i += 1

func _hover_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.14, 0.2, 0.9)
	s.content_margin_left = 2
	s.content_margin_right = 2
	return s

func _pick(idx: int) -> void:
	_clear_options()
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Dialog.choice_made.emit(idx)

func _on_end() -> void:
	_box.visible = false
	_clear_options()
	if not TestHarness.test_mode and not Phone.is_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_prompt(text: String) -> void:
	_prompt.text = text

func _unhandled_input(event: InputEvent) -> void:
	# Выбор варианта клавишами 1..9.
	if _box.visible and not Dialog.choices_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var key: int = event.physical_keycode
			if key >= KEY_1 and key <= KEY_9:
				var idx: int = key - KEY_1
				if idx < _options.get_child_count():
					get_viewport().set_input_as_handled()
					_pick(idx)
		return
	# Пробел/Enter — промотать реплику (когда вариантов нет).
	if _box.visible and Dialog.active and event.is_action_pressed("ui_accept"):
		Dialog.request_skip()
		get_viewport().set_input_as_handled()
