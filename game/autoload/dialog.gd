extends Node
## Диалоги: реплики с субтитрами + выборы. Пока Dialog.active — игрок заморожен
## (Скайрим-стиль), курсор освобождён для тыканья вариантов.

signal line_shown(npc_name: String, text: String)
signal choices_shown(choices: Array)
signal choice_made(index: int)
signal dialog_ended
signal prompt_changed(text: String)

var active := false

func _ready() -> void:
	add_child(preload("res://ui/dialog/dialog_ui.gd").new())

func say(npc_name: String, text: String, dur: float = 2.2) -> void:
	active = true
	line_shown.emit(npc_name, text)
	await get_tree().create_timer(dur).timeout

func choose(choices: Array) -> int:
	_current_choices = choices
	choices_shown.emit(choices)
	if TestHarness.test_mode and TestHarness.auto_choice >= 0:
		_current_choices = []
		return TestHarness.auto_choice
	var idx: int = await choice_made
	_current_choices = []
	return idx

func hide_choices() -> void:
	choices_shown.emit([])

func choices_empty() -> bool:
	return _current_choices.is_empty()

var _current_choices: Array = []
## (заполняется в choose)

func end() -> void:
	active = false
	dialog_ended.emit()

func set_prompt(text: String) -> void:
	prompt_changed.emit(text)
