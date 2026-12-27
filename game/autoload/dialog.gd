extends Node
## Диалоги: реплики с субтитрами + выборы. Пока Dialog.active — игрок заморожен
## (Скайрим-стиль), курсор освобождён для тыканья вариантов.

signal line_shown(npc_name: String, text: String)
signal choices_shown(choices: Array)
signal choice_made(index: int)
signal dialog_ended
signal prompt_changed(text: String)

var active := false
## Пробел: досрочно перейти к следующей реплике.
var _line_skipped := false
var _choices_open := false

signal objective_changed(text: String)

var objective := ""

## Система целей: подсказка игроку, что делать сейчас (кратко, внизу слева).
func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)

## Сброс состояния перед новым прохождением (эпилог → меню).
func reset_run() -> void:
	Phone.reset_run()
	PhotoRegistry.reset_run()
	AudioDirector.silence()
	AudioDirector.set_layer_bulk({"vent": 0.0, "fridge": 0.0, "street": 0.0, "pc": 0.0, "music": 0.0, "crowd": 0.0, "sub": 0.0})
	objective = ""
	objective_changed.emit("")

func _ready() -> void:
	add_child(preload("res://ui/dialog/dialog_ui.gd").new())
	add_child(preload("res://ui/objective/objective_label.gd").new())

func say(npc_name: String, text: String, dur: float = -1.0) -> void:
	active = true
	_line_skipped = false
	line_shown.emit(npc_name, text)
	# Длительность по длине строки — длинные монологи не пролетают.
	if dur < 0.0:
		dur = clampf(1.2 + text.length() * 0.055, 2.2, 6.0)
	var deadline := Time.get_ticks_msec() + int(dur * 1000.0)
	# Ждём таймер ИЛИ пробел (промотка), с проверкой каждый кадр.
	while Time.get_ticks_msec() < deadline and not _line_skipped:
		await get_tree().process_frame
	_line_skipped = false

func request_skip() -> void:
	## Пробел в диалоге без вариантов — промотать реплику.
	if active and _choices_open == false:
		_line_skipped = true

func choose(choices: Array) -> int:
	_current_choices = choices
	_choices_open = true
	choices_shown.emit(choices)
	if TestHarness.test_mode and TestHarness.auto_choice >= 0:
		_current_choices = []
		_choices_open = false
		return TestHarness.auto_choice
	var idx: int = await choice_made
	_current_choices = []
	_choices_open = false
	return idx

func hide_choices() -> void:
	_current_choices = []
	_choices_open = false
	choices_shown.emit([])

func choices_empty() -> bool:
	return _current_choices.is_empty()

var _current_choices: Array = []
## (заполняется в choose)

func end() -> void:
	# Пока открыт выбор — диалог нельзя закрыть (гонки параллельных цепочек).
	if _choices_open:
		return
	active = false
	dialog_ended.emit()

func set_prompt(text: String) -> void:
	prompt_changed.emit(text)
