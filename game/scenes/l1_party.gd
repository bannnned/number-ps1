extends Node3D
## Сцена 1 «Тусовка» (L1) — каркас целей: девушка → друг с фото надписи →
## отправить сообщение → месиво → реакции → «это твоя комната?» → тишина →
## друг и девушка сходятся → выход. «Мир, полный людей» — который потом пустеет.

var talked_girl := false
var talked_friend := false
var sent_stage1 := false
var sent_stage2 := false
var can_leave := false
var _friend_ready := false

var _toilet_light: OmniLight3D

func _ready() -> void:
	Game.current_location = "l1_party"
	AudioDirector.set_layer_bulk({"music": 0.55, "crowd": 0.5, "vent": 0.35, "street": 0.05})
	Game.set_tension(6.0)
	$Girl.on_interact = _talk_girl
	$Friend.on_interact = _talk_friend
	$Door.on_interact = _leave
	$Toilet.on_interact = _read_toilet
	Phone.choice_sent.connect(_on_choice_sent)
	Dialog.set_objective("Поговори с девушкой")
	TestHarness.log_event("scene_entered", {"scene": "l1_party"})
	_toilet_light = $ToiletLight
	_friend_enters.call_deferred()

func _process(_delta: float) -> void:
	if _toilet_light != null:
		var t := Time.get_ticks_msec() / 1000.0
		var flicker := 0.3 + 0.15 * sin(t * 13.0) + 0.1 * sin(t * 31.0)
		if fmod(t, 7.0) < 0.12:
			flicker = 0.02
		_toilet_light.light_energy = maxf(flicker, 0.02)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec * (0.2 if TestHarness.test_mode else 1.0)).timeout

func _friend_enters() -> void:
	# Друг возвращается из коридора с телефоном — физически идёт к группе.
	await _wait(4.0)
	$Friend.walk_to(Vector3(-5.4, 0, 1.2), 1.7, func():
		_friend_ready = true
		if talked_girl:
			Dialog.set_objective("Посмотри, что принёс друг")
		TestHarness.log_event("friend_arrived", {}))

func _talk_girl() -> void:
	if Dialog.active:
		return
	if talked_girl:
		await Dialog.say("Девушка", "Ну что, стал меньше умничать?")
		Dialog.end()
		return
	await Dialog.say("Девушка", "Ты всегда так много умничаешь?")
	var c: int = await Dialog.choose(["Нет. Иногда я сплю.", "Бывает."])
	Dialog.hide_choices()
	if c == 0:
		await Dialog.say("Девушка", "Ха. Всё, ты в любимцах.")
	else:
		await Dialog.say("Девушка", "Ну-ну.")
	await Dialog.say("", "Вечер складывается. Пока складывается.")
	Dialog.end()
	talked_girl = true
	if _friend_ready:
		Dialog.set_objective("Посмотри, что принёс друг")
	else:
		Dialog.set_objective("Друг сейчас вернётся")
	TestHarness.log_event("party_girl_talked", {})

func _talk_friend() -> void:
	if Dialog.active:
		return
	if not _friend_ready:
		await Dialog.say("Друг", "Секунду, я только с улицы.")
		Dialog.end()
		return
	if talked_friend:
		await Dialog.say("Друг", "Ну так что, отправил?")
		Dialog.end()
		return
	await Dialog.say("Друг", "Смотрите, что там написано в туалете.")
	Phone.push_photo("p02", "friend")
	await Dialog.say("", "Все смотрят в экран телефона.")
	await Dialog.say("Друг", "«Напиши, если ты долбоёб». И номер какой-то.")
	await Dialog.say("Друг", "Ну пиши.")
	var c: int = await Dialog.choose(["Боишься?", "Сам пиши"])
	Dialog.hide_choices()
	if c == 0:
		await Dialog.say("Друг", "Я не долбоёб.")
	else:
		await Dialog.say("Друг", "Да пошёл ты. Сам пиши.")
	await Dialog.say("Девушка", "Ну давай.")
	await Dialog.say("Я", "Беру телефон. Не основной аккаунт — старый, почти без переписок.")
	Dialog.end()
	talked_friend = true
	Phone.set_choices("unknown", ["сам ты долбоёб", "кто это?"])
	Dialog.set_objective("Открой телефон и отправь сообщение")
	TestHarness.log_event("party_friend_talked", {})

func _on_choice_sent(thread_id: String, _index: int) -> void:
	if thread_id != "unknown":
		return
	if not sent_stage1:
		sent_stage1 = true
		TestHarness.log_event("party_message_sent", {})
		await _wait(4.0)
		Phone.push_photo("p01")
		await _wait(1.0)
		await Dialog.say("Друг", "Фу. Это что вообще?")
		await Dialog.say("Девушка", "Может, мясо?")
		await Dialog.say("Друг", "Он там шаурму собирает)")
		await Dialog.say("", "Девушка смеётся. Слишком громко. Герой замечает, на кого она смотрит.")
		Dialog.end()
		Game.set_tension(14.0)
		Phone.set_choices("unknown", ["это твоя комната, мудак?", "смешно"])
		Dialog.set_objective("Ответь: это его комната?")
	elif not sent_stage2:
		sent_stage2 = true
		await _wait(3.0)
		await Dialog.say("", "Ответа нет.")
		await Dialog.say("Друг", "Ладно. Пошли отсюда, что ли.")
		Dialog.end()
		# Друг и девушка сходятся — герой остаётся вне круга.
		$Friend.walk_to(Vector3(-7.4, 0, 2.4), 1.4)
		$Girl.walk_to(Vector3(-8.0, 0, 1.7), 1.4)
		$Friend.mode = "idle"
		$Girl.mode = "idle"
		can_leave = true
		Game.set_tension(20.0)
		Dialog.set_objective("Выйди на улицу")

func _read_toilet() -> void:
	if Dialog.active:
		return
	await Dialog.say("", "Внутри, на стене, нацарапано маркером:")
	await Dialog.say("", "«НАПИШИ, ЕСЛИ ТЫ ДОЛБОЁБ@8-926-13__»")
	await Dialog.say("", "Кто-то начал писать номер и бросил.")
	Dialog.end()
	TestHarness.log_event("toilet_read", {})

func _leave() -> void:
	if not can_leave:
		await Dialog.say("", "Ещё рано. Вечер не закончен.")
		Dialog.end()
		return
	# Бит сцены 2: компания расходится, герой идёт один.
	await Dialog.say("Друг", "Ну, я спать.")
	await Dialog.say("Девушка", "Я с тобой.")
	await Dialog.say("", "Толпа распадается. Гул остаётся.")
	Dialog.end()
	Game.set_tension(15.0)
	TestHarness.log_event("party_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/l3_uni.tscn")
