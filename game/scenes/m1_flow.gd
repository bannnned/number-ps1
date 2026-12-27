extends Node3D
## Сцены 2–6 «Улица» (L2): одиночество, серия фото, «это я».
## Каркас: лес (новый аккаунт) → дорожка (наводка) → остановка/двор/универ →
## лес с телом → «это я» → у друга.

var _scale := 1.0

func _ready() -> void:
	Game.current_location = "m1_street"
	_scale = 0.2 if TestHarness.test_mode else 1.0
	PhotoRegistry.photo_identified.connect(_on_identified)
	# Переход «толпа → пустота»: гул улицы приходит почти из тишины.
	AudioDirector.duck(2.5, 0.1)
	_flow.call_deferred()

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec * _scale).timeout

func _flow() -> void:
	Game.set_tension(14.0)
	await _wait(3.0)
	Phone.add_message("friend", "them", "ты дома?")
	Phone.set_choices("friend", ["да", "почти"])
	Dialog.set_objective("Ответь другу")
	await _wait(5.0)
	# Сцена 2: фото ночного леса с нового аккаунта — география стала невероятной.
	Phone.push_photo("p09")
	await _wait(1.0)
	await Dialog.say("", "Лес. Ты там не был.")
	Dialog.end()
	await _wait(4.0)
	Phone.push_photo("p04")
	Dialog.set_objective("Наведи фото на местность")
	_after(3.0, func():
		Phone.add_message("friend", "them", "откуда это фото?"))
	# дальше управляет _on_identified

func _on_identified(id: String) -> void:
	match id:
		"p04":
			Game.set_tension(22.0)
			_after(2.0, func():
				await Dialog.say("", "Снято с дорожки. Ты эту дорожку знаешь.")
				Dialog.end())
			_after(6.0, func():
				Phone.push_photo("p05")
				Dialog.set_objective("Наведи фото на местность"))
		"p05":
			Game.set_tension(42.0)
			_after(2.0, func():
				Phone.add_message("unknown", "them", "[фото]"))
			_after(4.0, func():
				Phone.push_photo("p10"))
			_after(6.0, func():
				await Dialog.say("", "Снова лес. На земле что-то лежит.")
				Dialog.end())
			_after(9.0, func():
				Phone.push_photo("p11")
				Dialog.set_objective("Наведи фото на местность"))
		"p11":
			Game.set_tension(78.0)
			Dialog.set_objective("")
			# «Просто долгое молчание» — гул исчезает и возвращается.
			_after(1.0, func():
				AudioDirector.duck(2.0, 0.05))
			_serial_p11.call_deferred()
			TestHarness.log_event("m1_flow_complete", {})

## Сериализованная кульминация: реплики и выбор не перебивают друг друга.
func _serial_p11() -> void:
	await _wait(1.5)
	await Dialog.say("", "Это я. Только что там стоял.")
	Dialog.end()
	await _wait(1.5)
	await Dialog.say("", "Ты отправляешь фото. Жалеешь сразу.")
	Dialog.end()
	var c: int = await Dialog.choose(["смотри", "не открывай"])
	Dialog.hide_choices()
	await Dialog.say("Друг", "...")
	Dialog.end()
	Phone.add_message("friend", "them", "эй. где ты. отвечай")
	Phone.add_message("friend", "them", "это улица твоя?")
	await _wait(4.0)
	# Сцена 8: к другу, ночёвка, утром — своя квартира.
	get_tree().change_scene_to_file("res://scenes/l6_friend.tscn")

func _after(sec: float, action: Callable) -> void:
	await _wait(sec)
	action.call()
