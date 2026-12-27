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
	$Board.on_interact = _board
	$Stairs.on_interact = _stairs
	$Cooler.on_interact = _cooler
	$Npc2.focus_on($Board1)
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
	_stage_actors()

func _board() -> void:
	if Dialog.active:
		return
	await Dialog.say("", "Списки групп. Твоей фамилии нет. Или есть — не найти.")
	Dialog.end()

func _stairs() -> void:
	if Dialog.active:
		return
	await Dialog.say("", "Пары наверху. Не там.")
	Dialog.end()

func _cooler() -> void:
	if Dialog.active:
		return
	await Dialog.say("", "Придётся ждать, пока нальётся.")
	Dialog.end()

## После разговора герои уходят «на пары» — к аудитории Door4, болтая друг с другом.
func _stage_actors() -> void:
	$Girl.walk_to(Vector3(0.25, 0, -1.2), 1.4, _girl_arrived)
	$Friend.walk_to(Vector3(0.75, 0, -1.2), 1.4, _friend_arrived)

func _girl_arrived() -> void:
	$Girl.face_point(Vector3(0.5, 0, -2))
	$Girl.talk_to($Friend)

func _friend_arrived() -> void:
	$Friend.face_point(Vector3(0.5, 0, -2))
	$Friend.talk_to($Girl, true)

func _leave() -> void:
	Game.set_tension(18.0)
	TestHarness.log_event("l3_left", {})
	get_tree().change_scene_to_file.call_deferred("res://scenes/m1_street.tscn")
