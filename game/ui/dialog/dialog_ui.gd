extends CanvasLayer
## UI диалогов: субтитры снизу + кнопки выборов + подсказка взаимодействия.

var _subtitle_name: Label
var _subtitle_text: Label
var _choices_hbox: HBoxContainer
var _prompt: Label

func _ready() -> void:
	layer = 25

	_prompt = Label.new()
	_prompt.text = ""
	_prompt.position = Vector2(96, 200)
	_prompt.add_theme_font_size_override("font_size", 9)
	_prompt.add_theme_color_override("font_color", Color(1, 1, 0.8))
	add_child(_prompt)

	_subtitle_name = Label.new()
	_subtitle_name.position = Vector2(10, 176)
	_subtitle_name.add_theme_font_size_override("font_size", 10)
	_subtitle_name.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	add_child(_subtitle_name)

	_subtitle_text = Label.new()
	_subtitle_text.position = Vector2(10, 190)
	_subtitle_text.size = Vector2(300, 24)
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_text.add_theme_font_size_override("font_size", 9)
	add_child(_subtitle_text)

	_choices_hbox = HBoxContainer.new()
	_choices_hbox.position = Vector2(30, 158)
	_choices_hbox.size = Vector2(260, 20)
	_choices_hbox.add_theme_constant_override("separation", 8)
	add_child(_choices_hbox)

	Dialog.line_shown.connect(_on_line)
	Dialog.choices_shown.connect(_on_choices)
	Dialog.prompt_changed.connect(_on_prompt)
	_subtitle_name.visible = false
	_subtitle_text.visible = false

func _on_line(npc_name: String, text: String) -> void:
	_subtitle_name.text = npc_name
	_subtitle_text.text = text
	_subtitle_name.visible = true
	_subtitle_text.visible = true

func _on_choices(choices: Array) -> void:
	for c in _choices_hbox.get_children():
		c.queue_free()
	if choices.is_empty():
		return
	var i := 0
	for choice in choices:
		var b := Button.new()
		b.text = str(choice)
		b.add_theme_font_size_override("font_size", 9)
		var idx := i
		b.pressed.connect(func():
			for c in _choices_hbox.get_children():
				c.queue_free()
			Dialog.choice_made.emit(idx))
		_choices_hbox.add_child(b)
		i += 1

func _on_prompt(text: String) -> void:
	_prompt.text = text
