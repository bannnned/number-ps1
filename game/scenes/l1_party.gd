extends Node3D
## Сцена 1 «Тусовка» (L1): туториал под видом вечеринки.
## Диалоги с другом и девушкой → фото надписи → игрок пишет в unknown →
## приходит месиво → можно выйти на улицу (m1_street).

var talked_friend := false
var talked_girl := false
var sent_message := false
var can_leave := false

var _task_given := false

func _ready() -> void:
	Game.current_location = "l1_party"
	AudioDirector.set_layer("fridge", 0.35)
	AudioDirector.set_layer("street", 0.12)
	$Friend.on_interact = _talk_friend
	$Girl.on_interact = _talk_girl
	$Door.on_interact = _leave
	Phone.choice_sent.connect(_on_choice_sent)
	Game.set_tension(6.0)
	TestHarness.log_event("scene_entered", {"scene": "l1_party"})
	_toilet_light = $ToiletLight

func _process(_delta: float) -> void:
	# Мигающая лампочка в туалете.
	if _toilet_light != null:
		var t := Time.get_ticks_msec() / 1000.0
		var flicker := 0.3 + 0.15 * sin(t * 13.0) + 0.1 * sin(t * 31.0)
		if fmod(t, 7.0) < 0.12:
			flicker = 0.02
		_toilet_light.light_energy = maxf(flicker, 0.02)

var _toilet_light: OmniLight3D

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _talk_friend() -> void:
	if Dialog.active:
		return
	await Dialog.say("Друг", "Смотрите, что там написано.")
	if not Phone.gallery.has("p02"):
		Phone.push_photo("p02", "friend")
	await Dialog.say("Друг", "Ну. Пиши.")
	var c: int = await Dialog.choose(["Боишься?", "Сам пиши"])
	Dialog.hide_choices()
	if c == 0:
		await Dialog.say("Друг", "Я не долбоёб.")
	else:
		await Dialog.say("Друг", "Да пошёл ты. Сам пиши.")
	Dialog.end()
	talked_friend = true
	_check_ready()
	TestHarness.log_event("party_friend_talked", {})

func _talk_girl() -> void:
	if Dialog.active:
		return
	await Dialog.say("Девушка", "Ты всегда так много умничаешь?")
	var c: int = await Dialog.choose(["Нет. Иногда я сплю.", "Промолчать"])
	Dialog.hide_choices()
	if c == 0:
		await Dialog.say("Девушка", "Смешно. Ну давай. Пиши.")
	else:
		await Dialog.say("Девушка", "Ну и молчи. Но письмо пусть кто-то пишет.")
	Dialog.end()
	talked_girl = true
	_check_ready()
	TestHarness.log_event("party_girl_talked", {})

func _check_ready() -> void:
	if (talked_friend or talked_girl) and not _task_given:
		_task_given = true
		Phone.set_choices("unknown", ["сам ты долбоёб", "кто это?"])

func _on_choice_sent(thread_id: String, _index: int) -> void:
	if thread_id != "unknown" or sent_message:
		return
	sent_message = true
	TestHarness.log_event("party_message_sent", {})
	await _wait(4.0)
	Phone.push_photo("p01")
	await Dialog.say("Друг", "Это что вообще?")
	await Dialog.say("Девушка", "Может, мясо?")
	await Dialog.say("Друг", "Он там шаурму собирает)")
	var c: int = await Dialog.choose(["это твоя комната, мудак?", "смешно"])
	Dialog.hide_choices()
	if c == 0:
		Phone.add_message("unknown", "me", "это твоя комната, мудак?")
	await _wait(2.0)
	await Dialog.say("", "Ответа нет.")
	await Dialog.say("Друг", "Ладно. Я пошёл. Встретимся на улице.")
	Dialog.end()
	can_leave = true
	TestHarness.log_event("party_can_leave", {})

func _leave() -> void:
	await Dialog.say("", "Следующий день.")
	Dialog.end()
	Game.set_tension(15.0)
	TestHarness.log_event("party_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/l3_uni.tscn")
