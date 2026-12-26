extends Node
## Диалоги: реплики с субтитрами + выборы. Используется NPC-сценами.
## say() awaitable; choose() ждёт клик игрока по варианту.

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
	choices_shown.emit(choices)
	if TestHarness.test_mode and TestHarness.auto_choice >= 0:
		return TestHarness.auto_choice
	var idx: int = await choice_made
	return idx

func hide_choices() -> void:
	choices_shown.emit([])

func end() -> void:
	active = false
	dialog_ended.emit()

func set_prompt(text: String) -> void:
	prompt_changed.emit(text)
