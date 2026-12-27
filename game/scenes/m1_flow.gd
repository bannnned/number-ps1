extends Node3D
## Флоу-контроллер M1: серия пушей и реакций. Пауза между событиями
## в тест-режиме ускоряется в 5 раз.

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
	Game.set_tension(8.0)
	await _wait(3.0)
	Phone.add_message("friend", "them", "ты дома?")
	Phone.set_choices("friend", ["да", "почти"])
	await _wait(5.0)
	Phone.push_photo("p01")
	await _wait(2.0)
	Phone.add_message("friend", "them", "что это у тебя)")
	Phone.set_choices("friend", ["хз", "шаверма?"])
	await _wait(4.0)
	Phone.push_photo("p09")
	await _wait(4.0)
	Phone.push_photo("p04")
	# дальше управляет _on_identified

func _on_identified(id: String) -> void:
	match id:
		"p04":
			Game.set_tension(22.0)
			_after(2.0, func():
				Phone.add_message("friend", "them", "откуда это фото?"))
			_after(6.0, func():
				Phone.push_photo("p05"))
		"p05":
			Game.set_tension(42.0)
			_after(2.0, func():
				Phone.add_message("unknown", "them", "[фото]"))
			_after(4.0, func():
				Phone.push_photo("p10"))
			_after(9.0, func():
				Phone.push_photo("p11"))
		"p11":
			Game.set_tension(78.0)
			# «Просто долгое молчание» — гул исчезает и возвращается.
			_after(1.0, func():
				AudioDirector.duck(2.0, 0.05))
			_after(1.5, func():
				Phone.add_message("friend", "them", "эй. где ты. отвечай"))
			_after(2.5, func():
				Phone.add_message("friend", "them", "это улица твоя?"))
			_after(8.0, func():
				# Сцена 8: к другу, ночёвка, утром — своя квартира.
				get_tree().change_scene_to_file("res://scenes/l6_friend.tscn"))
			TestHarness.log_event("m1_flow_complete", {})

func _after(sec: float, action: Callable) -> void:
	await _wait(sec)
	action.call()
