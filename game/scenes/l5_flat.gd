extends Node3D
## Сцена 13 «Не обернись» (L5, прототип): квартира, фото собственной спины,
## сужение управления. Игрок держится ~60 с или оборачивается — исход логируется.

var finale_active := false
var finale_done := ""
var _hold := 0.0
var _black: ColorRect
var _end_label: Label

func _ready() -> void:
	Game.current_location = "l5_flat"
	AudioDirector.set_layer_bulk({"fridge": 0.3, "vent": 0.2})
	$Bed.on_interact = _sleep
	$Door.on_interact = _door
	$Locks.on_interact = _locks
	$Fridge.on_interact = _fridge
	$CamSlot.on_interact = _cam
	Game.set_tension(25.0)
	Dialog.set_objective("Ложись спать")
	if not TestHarness.test_mode:
		_entry.call_deferred()
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	if pl != null and pl.get("camera") != null:
		pl.camera.fov = 58
	TestHarness.log_event("scene_entered", {"scene": "l5_flat"})
	_make_fade()
	if TestHarness.test_mode:
		_auto_flow.call_deferred()

func _make_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)
	_end_label = Label.new()
	_end_label.text = ""
	_end_label.set_anchors_preset(Control.PRESET_CENTER)
	_end_label.position = Vector2(60, 110)
	_end_label.size = Vector2(200, 40)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 10)
	_end_label.modulate = Color(1, 1, 1, 0)
	layer.add_child(_end_label)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _entry() -> void:
	await _wait(1.5)
	if finale_active:
		return
	await Dialog.say("", "Своя квартира. Слишком тихо.")
	Dialog.end()

func _sleep() -> void:
	if Dialog.active or finale_active:
		return
	_black.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.8)
	await tw.finished
	await _wait(2.0)
	var tw2 := create_tween()
	tw2.tween_property(_black, "color:a", 0.0, 0.8)
	await tw2.finished
	await Dialog.say("", "Утро. Всё тихо. Пока тихо.")
	Dialog.end()
	Game.set_tension(30.0)
	_begin_finale()

func _door() -> void:
	if finale_active:
		return
	await Dialog.say("", "Не открывается. Только сейчас — не открывается.")
	Dialog.end()

func _locks() -> void:
	if Dialog.active or finale_active:
		return
	await Dialog.say("", "Оборот. Ещё оборот. Цепочка.")
	Dialog.end()

func _fridge() -> void:
	if Dialog.active or finale_active:
		return
	await Dialog.say("", "Пельмени. Три раза за неделю.")
	Dialog.end()
	AudioDirector.set_layer("fridge", 0.5)
	await _wait(10.0)
	if not finale_active:
		AudioDirector.set_layer("fridge", 0.3)

func _cam() -> void:
	if Dialog.active:
		return
	if finale_active:
		await Dialog.say("", "Красный диод. Он не мигает.")
	else:
		await Dialog.say("", "Камера над шкафом. Раньше я её не замечал.")
	Dialog.end()

func _auto_flow() -> void:
	await _wait(1.0)
	if not finale_active:
		_begin_finale()

func _begin_finale() -> void:
	if finale_active:
		return
	finale_active = true
	TestHarness.log_event("finale_begin", {})
	if has_node("CamSlot"):
		# M4: камера проявляется в кадре.
		$CamSlot/Model.visible = true
		$CamSlot/Led.visible = true
	# Фото собственной спины — рендер из мира за спиной игрока.
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var back: Vector3 = player.basis.z
	var ppos: Vector3 = player.global_position + back * 2.0 + Vector3(0, 0.6, 0)
	var head: Vector3 = player.global_position + Vector3(0, 1.55, 0)
	PhotoRegistry.register("p13", {"source": "world", "functional": false,
		"pos": ppos, "look_at": head, "note": "Это ты. Только что."})
	Phone.push_photo("p13")
	await _wait(5.0)
	player.set_finale(true)
	_hold = 0.0
	Game.set_tension(95.0)
	if not TestHarness.test_mode:
		await Dialog.say("", "Не оборачивайся.")
		Dialog.end()
		await Dialog.say("Друг (чат)", "где ты. отвечай немедленно")
		Dialog.end()

func _process(delta: float) -> void:
	if not finale_active or finale_done != "":
		return
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player == null or not player.finale_mode:
		return
	_hold += delta
	var limit := 8.0 if TestHarness.test_mode else 60.0
	if player.yaw_dev > 0.7:
		_cut("turned")
	elif _hold >= limit:
		_cut("held")

func _cut(way: String) -> void:
	finale_done = way
	finale_active = false
	TestHarness.log_event("finale_end", {"way": way, "hold": _hold})
	AudioDirector.silence()
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player != null:
		player.set_finale(false)
	if TestHarness.test_mode:
		return
	_black.color.a = 1.0
	# Эпилог: «тёплый гул новой тусовки, страшнее стингера» — тишину оживляем.
	AudioDirector.revive()
	AudioDirector.set_layer_bulk({"vent": 0.2, "music": 0.25, "crowd": 0.3})
	await _wait(3.0)
	_end_label.text = "..."
	var tw := create_tween()
	tw.tween_property(_end_label, "modulate:a", 1.0, 1.5)
	await tw.finished
	await _wait(2.0)
	_end_label.text = "Позже. Другое место.\nЧей-то телефон вибрирует."
	await _wait(3.0)
	_end_label.text = "Месиво.\nВ углу кадра — твой линолеум."
	await _wait(3.0)
	_end_label.text = "Новое сообщение. Неизвестный аккаунт."
	await _wait(3.0)
	_end_label.text = "НОМЕР."
	await _wait(3.0)
	# Эпилог замыкается: сброс и возврат на титул.
	Game.reset_run()
	get_tree().change_scene_to_file.call_deferred("res://scenes/menu.tscn")
