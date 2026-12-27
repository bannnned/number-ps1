extends Node3D
## Сцена 3 «Университет» (L3): день, коридор, друзья, вибрация — можно не доставать.

var talked := false

func _ready() -> void:
	Game.current_location = "l3_uni"
	AudioDirector.set_layer("street", 0.1)
	AudioDirector.set_layer("vent", 0.2)
	$Girl.on_interact = _talk
	$Friend.on_interact = _talk
	$Exit.on_interact = _leave
	Game.set_tension(15.0)
	Dialog.set_objective("Поговори с девушкой")
	TestHarness.log_event("scene_entered", {"scene": "l3_uni"})
	if TestHarness.test_mode:
		_auto.call_deferred()
	else:
		_push_later.call_deferred()

func _push_later() -> void:
	await _wait(12.0)
	if not Phone.gallery.has("p03"):
		Phone.push_photo("p03")
		if not Dialog.active:
			await Dialog.say("", "Промзона. Ты там не бываешь.")
			Dialog.end()

func _auto() -> void:
	await get_tree().create_timer(0.5).timeout
	if not Phone.gallery.has("p03"):
		Phone.push_photo("p03")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec * (0.2 if TestHarness.test_mode else 1.0)).timeout

func _talk() -> void:
	if Dialog.active:
		return
	if talked:
		await Dialog.say("Девушка", "Мы на пары. Тебе тоже пора.")
		Dialog.end()
		return
	await Dialog.say("Девушка", "О, привет.")
	var c: int = await Dialog.choose(["Привет.", "..."])
	Dialog.hide_choices()
	if c == 1:
		await Dialog.say("Девушка", "Ну не здороваешься. Ладно.")
	await Dialog.say("Друг", "Ты куда пропал вчера?")
	var c2: int = await Dialog.choose(["Домой.", "Дела были."])
	Dialog.hide_choices()
	await Dialog.say("Друг", "А-а-а. Ну ок.")
	await Dialog.say("Девушка", "Ну что, твой долбоёб ответил?")
	await Dialog.say("", "Он молчит. И ты молчишь.")
	await Dialog.say("Девушка", "Мы на пары, ладно?")
	Dialog.end()
	talked = true
	Dialog.set_objective("Выйди из корпуса")

func _leave() -> void:
	Game.set_tension(18.0)
	TestHarness.log_event("l3_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/m1_street.tscn")
