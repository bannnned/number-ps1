extends Node3D
## Сцена 8 «У друга» (L6): рассказ, друг верит, ночёвка. Утром — своя квартира.

func _ready() -> void:
	Game.current_location = "l6_friend"
	AudioDirector.set_layer("fridge", 0.25)
	AudioDirector.set_layer("street", 0.2)
	$Friend.on_interact = _talk
	$Sofa.on_interact = _sleep
	Game.set_tension(50.0)
	TestHarness.log_event("scene_entered", {"scene": "l6_friend"})

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _talk() -> void:
	if Dialog.active:
		return
	await Dialog.say("Друг", "Ну. Рассказывай.")
	await Dialog.say("", "Ты рассказываешь. Про фото. Про улицу. Про спину.")
	await Dialog.say("Друг", "Покажи.")
	var c: int = await Dialog.choose(["Я удалил.", "Вот, смотри."])
	Dialog.hide_choices()
	if c == 0:
		await Dialog.say("Друг", "Все?")
		await Dialog.say("", "Я аккаунты блокировал. Переписку удалил.")
		await Dialog.say("Друг", "Зачем?")
		var c2: int = await Dialog.choose(["Не знаю. Не хотел это видеть.", "Чтобы не думать о них."])
		Dialog.hide_choices()
	else:
		await Dialog.say("Друг", "...")
		await Dialog.say("Друг", "Это снято у тебя во дворе.")
	await Dialog.say("Друг", "Ты не накручиваешь. Я верю.")
	await Dialog.say("Друг", "Оставайся здесь. Утром вместе пойдём.")
	Dialog.end()
	$Sofa.set_meta("can_sleep", true)
	TestHarness.log_event("l6_friend_talked", {})

func _sleep() -> void:
	if Dialog.active:
		return
	if not $Sofa.has_meta("can_sleep"):
		await Dialog.say("Друг", "Сначала расскажи, что случилось.")
		Dialog.end()
		return
	await Dialog.say("", "Вы не спите почти до утра. Но в четырёх стенах — спокойнее.")
	Dialog.end()
	Game.set_tension(35.0)
	await _wait(1.0)
	TestHarness.log_event("l6_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/l5_flat.tscn")
