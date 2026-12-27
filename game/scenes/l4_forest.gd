extends Node3D
## Сцена «Лесополоса ночью» (L4): тропа на север через лес, развилка,
## окна-глаза домов на севере. Флоу: вход → суб-дрон растёт с глубиной →
## развилка («Ты здесь не был. Никогда.») → возврат к дороге
## («Шаги за спиной. Или эхо.») + сгущение тревоги.

var _fork_done := false
var _return_done := false

func _ready() -> void:
	Game.current_location = "l4_forest"
	AudioDirector.set_layer_bulk({"vent": 0.1, "street": 0.05, "sub": 0.15})
	Game.set_tension(35.0)
	TestHarness.log_event("scene_entered", {"scene": "l4_forest"})
	Dialog.set_objective("Дойди до развилки")

func _process(_delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	# Суб-дрон: глубже в лес (z от -16 до -2) — гуще гул, зажат в 0.15..0.4.
	var depth := clampf((-player.position.z - 4.0) / 12.0, 0.0, 0.4)
	AudioDirector.set_layer("sub", clampf(depth * 0.4 + 0.15, 0.15, 0.4))
	# Развилка: первый заход на север (z < -8).
	if not _fork_done and player.position.z < -8.0:
		_fork_done = true
		_fork()
	# Выход: после развилки вернулся к дороге (z > -16).
	elif _fork_done and not _return_done and player.position.z > -16.0:
		_return_done = true
		_return()

func _fork() -> void:
	await Dialog.say("", "Ты здесь не был. Никогда.")
	Dialog.end()
	Dialog.set_objective("Вернись к дороге")
	TestHarness.log_event("forest_fork_seen", {})

func _return() -> void:
	# Развилочная реплика могла ещё идти — не перебиваем её.
	while Dialog.active:
		await get_tree().process_frame
	await Dialog.say("", "Шаги за спиной. Или эхо.")
	Dialog.end()
	AudioDirector.duck(2.0, 0.05)
	Game.set_tension(55.0)
	TestHarness.log_event("forest_returned", {})
