extends Node3D
## Сцена 8 «У друга» (L6): рассказ, друг верит, ночёвка. Утром — своя квартира.

var talked := false

func _ready() -> void:
	Game.current_location = "l6_friend"
	AudioDirector.set_layer_bulk({"fridge": 0.25, "street": 0.2, "music": 0.08, "crowd": 0.0})
	$Friend.on_interact = _talk
	$Sofa.on_interact = _sleep
	$EntryDoor.on_interact = _entry_door
	$KitchenTable.on_interact = _tea
	Game.set_tension(30.0)
	_tv_light = $TVLight
	# Тесная комната: PS1-зум.
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	if pl != null and pl.get("camera") != null:
		pl.camera.fov = 58
	Dialog.set_objective("Расскажи другу")
	TestHarness.log_event("scene_entered", {"scene": "l6_friend"})

func _process(_delta: float) -> void:
	if _tv_light != null:
		var t := Time.get_ticks_msec() / 1000.0
		# Мерцание телевизора: синие пульсации на стенах.
		_tv_light.light_energy = 0.3 + 0.2 * absf(sin(t * 7.3) * sin(t * 2.1)) + 0.08 * sin(t * 21.0)

var _tv_light: OmniLight3D

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _entry_door() -> void:
	if Dialog.active:
		return
	await Dialog.say("", "Друг запер на два оборота. Не обсуждалось.")
	Dialog.end()

func _tea() -> void:
	if Dialog.active:
		return
	if not talked:
		await Dialog.say("", "Позже. Сначала — рассказ.")
		Dialog.end()
		return
	await Dialog.say("", "Он молча наливает два. Горячо.")
	Dialog.end()

func _talk() -> void:
	if Dialog.active:
		return
	if talked:
		await Dialog.say("Друг", "Спи давай. Утром вместе пойдём.")
		Dialog.end()
		return
	await Dialog.say("Друг", "Ну. Рассказывай.")
	await Dialog.say("", "Ты рассказываешь. Про фото. Про улицу. Про то, что за тобой ходят.")
	await Dialog.say("Друг", "Покажи.")
	var c: int = await Dialog.choose(["Я удалил.", "Вот, смотри."])
	Dialog.hide_choices()
	if c == 0:
		Phone.gallery.clear()
		TestHarness.log_event("gallery_cleared", {})
		await Dialog.say("Друг", "Все?")
		await Dialog.say("", "Аккаунты заблокированы. Переписка удалена.")
		await Dialog.say("Друг", "Зачем?")
		var c2: int = await Dialog.choose(["Не знаю. Не хотел это видеть.", "Чтобы не думать о них."])
		Dialog.hide_choices()
		if c2 == 0:
			await Dialog.say("Друг", "Логично.")
		else:
			await Dialog.say("Друг", "Так не думают. Так прячутся.")
	else:
		await Dialog.say("Друг", "...")
		await Dialog.say("Друг", "Это снято у тебя во дворе.")
	await Dialog.say("Друг", "Это не показалось. Я верю.")
	await Dialog.say("Друг", "Оставайся здесь. Утром вместе пойдём.")
	Dialog.end()
	talked = true
	$Sofa.set_meta("can_sleep", true)
	Dialog.set_objective("Поспи на диване")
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
	Game.set_tension(20.0)
	await _wait(1.0)
	TestHarness.log_event("l6_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/l5_flat.tscn")
