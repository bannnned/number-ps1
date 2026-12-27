extends Node
## Диалоги: реплики с субтитрами + выборы. Пока Dialog.active — игрок заморожен
## (Скайрим-стиль), курсор освобождён для тыканья вариантов.

signal line_shown(npc_name: String, text: String)
signal choices_shown(choices: Array)
signal choice_made(index: int)
signal dialog_ended
signal prompt_changed(text: String)

var active := false

signal objective_changed(text: String)

var objective := ""

## Система целей: подсказка игроку, что делать сейчас (кратко, внизу слева).
func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)

func _ready() -> void:
	add_child(preload("res://ui/dialog/dialog_ui.gd").new())
	add_child(preload("res://ui/objective/objective_label.gd").new())

func say(npc_name: String, text: String, dur: float = -1.0) -> void:
	active = true
	line_shown.emit(npc_name, text)
	# Длительность по длине строки — длинные монологи не пролетают.
	if dur < 0.0:
		dur = clampf(1.2 + text.length() * 0.055, 2.2, 6.0)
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
