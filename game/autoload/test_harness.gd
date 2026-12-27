extends Node
## Тест-харнесс: наш «Godot MCP».
##  - --test-scene=<id> (после --) запускает автопрогон и пишет результат в лог
##  - F12 = скриншот + событие в лог
##  - F3 = дебаг-оверлей (fps, tension, позиция, статус теста)
## Лог: user://logs/session_log.jsonl, скриншоты: user://shots/

const LOG_PATH := "user://logs/session_log.jsonl"
const SHOT_DIR := "user://shots"

var test_mode := false
var test_script := ""
var auto_choice := -1

var _log_file: FileAccess
var _overlay_layer: CanvasLayer
var _overlay_label: Label
var _overlay_visible := true

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--test-scene="):
			test_mode = true
			test_script = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute("user://logs")
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	# Дебаг-оверлей и dev-клавиши — только в dev-сборках (в релизе чистый экран).
	if OS.has_feature("release"):
		_overlay_visible = false
	log_event("session_start", {"args": args, "test_mode": test_mode, "test_script": test_script})
	_make_overlay()
	_overlay_layer.visible = _overlay_visible
	if test_mode:
		_run_smoke_test.call_deferred()

func log_event(type: String, data: Dictionary = {}) -> void:
	if _log_file == null:
		return
	var entry := {"t": Time.get_ticks_msec(), "type": type, "data": data}
	_log_file.store_line(JSON.stringify(entry))
	_log_file.flush()

func take_screenshot(shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		log_event("screenshot_failed", {"name": shot_name})
		return
	var path := "%s/%s_%d.png" % [SHOT_DIR, shot_name, Time.get_ticks_msec()]
	img.save_png(ProjectSettings.globalize_path(path))
	log_event("screenshot", {"path": path})

const SCENE_MAP := {
	"m0": "res://scenes/m0_greybox.tscn",
	"m1": "res://scenes/m1_street.tscn",
	"m2": "res://scenes/l1_party.tscn",
	"m3": "res://scenes/l5_flat.tscn",
	"m4": "res://scenes/l5_flat.tscn",
	"m5": "res://scenes/l6_friend.tscn",
	"m6": "res://scenes/l3_uni.tscn",
}

func _run_smoke_test() -> void:
	log_event("test_begin", {"script": test_script})
	# Сцена обычно передаётся аргументом запуска. Резерв: если запустили не с той сценой — переключаем.
	if SCENE_MAP.has(test_script) and get_tree().current_scene != null \
			and get_tree().current_scene.scene_file_path != SCENE_MAP[test_script]:
		get_tree().change_scene_to_file.call_deferred(SCENE_MAP[test_script])
	var vp_size := get_viewport().get_visible_rect().size
	log_event("viewport", {"size": [vp_size.x, vp_size.y]})
	await get_tree().create_timer(1.5).timeout
	if test_script == "m1":
		await _run_m1_test()
		return
	if test_script == "m2":
		await _run_m2_test()
		return
	if test_script == "m3" or test_script == "m4":
		await _run_m3_test()
		return
	if test_script == "m5":
		await _run_m5_test()
		return
	if test_script == "m6":
		await _run_m6_test()
		return
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var ok := true
	if player == null:
		ok = false
		log_event("check_failed", {"what": "player_missing"})
	else:
		var cam: Camera3D = player.get_node_or_null("Camera3D")
		var cam_ok: bool = cam != null and cam.current
		if not cam_ok:
			ok = false
		log_event("check_player", {"found": true, "camera_current": cam_ok, "pos": [player.position.x, player.position.y, player.position.z]})
	Game.set_tension(35.0)
	await get_tree().create_timer(1.0).timeout
	take_screenshot(test_script if test_script != "" else "test")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

## M1: полный e2e — пуш серии, matching p04/p05/p11, эскалация tension.
func _run_m1_test() -> void:
	var ok := true
	var t0 := Time.get_ticks_msec()
	while Phone.gallery.size() == 0 and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	log_event("m1_push_seen", {"gallery": Phone.gallery, "ms": Time.get_ticks_msec() - t0})
	if Phone.gallery.size() == 0:
		ok = false
		log_event("check_failed", {"what": "no_push"})
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player == null:
		ok = false
		log_event("check_failed", {"what": "player_missing"})
	if ok:
		for pid in ["p04", "p05", "p11"]:
			# ждём, пока фото придёт в галерею
			t0 = Time.get_ticks_msec()
			while not Phone.gallery.has(pid) and Time.get_ticks_msec() - t0 < 30000:
				await get_tree().process_frame
			if not Phone.gallery.has(pid):
				ok = false
				log_event("check_failed", {"what": "push_missing_" + pid})
				break
			var p: Dictionary = PhotoRegistry.get_photo(pid)
			player.global_position = p["pos"]
			player.look_at(Vector3(p["look_at"].x, player.global_position.y, p["look_at"].z))
			await get_tree().create_timer(0.4).timeout
			var res: Dictionary = PhotoRegistry.evaluate(player.global_transform, pid)
			log_event("m1_match", {"id": pid, "matched": res.get("matched", false), "tension": Game.tension})
			if not res.get("matched", false):
				ok = false
				log_event("check_failed", {"what": "match_failed_" + pid})
				break
			await get_tree().create_timer(0.6).timeout
	log_event("m1_tension_final", {"tension": Game.tension, "flow_complete": Phone.gallery.has("p11")})
	if Game.tension < 70.0:
		ok = false
		log_event("check_failed", {"what": "tension_low"})
	take_screenshot("m1")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

## M2: сцена 1 «тусовка» — диалоги, письмо, приход месива, разрешение выйти.
## M2: сцена 1 «тусовка» — полный каркас целей: девушка → друг → отправка →
## месиво → реакции → ответ → тишина → выход.
func _run_m2_test() -> void:
	var t0: int = 0
	var ok := true
	auto_choice = 0
	await get_tree().create_timer(1.0).timeout
	var scene: Node = get_tree().current_scene
	if scene == null or not scene.has_method("_talk_friend"):
		ok = false
		log_event("check_failed", {"what": "scene_wrong", "scene": scene})
	if ok:
		await scene._talk_girl()
		if not scene.talked_girl:
			ok = false
			log_event("check_failed", {"what": "girl_not_talked"})
	if ok:
		# ждём, пока друг дойдёт до группы
		t0 = Time.get_ticks_msec()
		while not scene._friend_ready and Time.get_ticks_msec() - t0 < 30000:
			await get_tree().process_frame
		if not scene._friend_ready:
			ok = false
			log_event("check_failed", {"what": "friend_never_arrived"})
	if ok:
		await scene._talk_friend()
		t0 = Time.get_ticks_msec()
		while Phone.threads.get("unknown", {}).get("choices", []).is_empty() \
				and Time.get_ticks_msec() - t0 < 10000:
			await get_tree().process_frame
		if Phone.threads.get("unknown", {}).get("choices", []).is_empty():
			ok = false
			log_event("check_failed", {"what": "no_stage1_choices"})
	if ok:
		Phone.add_message("unknown", "me", "сам ты долбоёб")
		Phone.choice_sent.emit("unknown", 0)
		t0 = Time.get_ticks_msec()
		while not Phone.gallery.has("p01") and Time.get_ticks_msec() - t0 < 15000:
			await get_tree().process_frame
		if not Phone.gallery.has("p01"):
			ok = false
			log_event("check_failed", {"what": "p01_not_pushed"})
	if ok:
		# ждём, пока установятся варианты второго сообщения
		t0 = Time.get_ticks_msec()
		while Phone.threads.get("unknown", {}).get("choices", []).is_empty() \
				and Time.get_ticks_msec() - t0 < 20000:
			await get_tree().process_frame
		if Phone.threads.get("unknown", {}).get("choices", []).is_empty():
			ok = false
			log_event("check_failed", {"what": "no_stage2_choices"})
	if ok:
		Phone.add_message("unknown", "me", "это твоя комната, мудак?")
		Phone.choice_sent.emit("unknown", 0)
		t0 = Time.get_ticks_msec()
		while not scene.can_leave and Time.get_ticks_msec() - t0 < 20000:
			await get_tree().process_frame
		if not scene.can_leave:
			ok = false
			log_event("check_failed", {"what": "cannot_leave"})
		# Визуальная проверка туалета: телепорт к проёму (север).
		var pl: Node3D = get_tree().get_first_node_in_group("player")
		if pl != null:
			pl.global_position = Vector3(-4.2, 0.05, -4.0)
			pl.look_at(Vector3(-4.2, pl.global_position.y, -7.0))
			await get_tree().create_timer(0.5).timeout
			take_screenshot("toilet")
	auto_choice = -1
	take_screenshot("m2")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

## M3/M4: финал «не обернись». m3 — обернулся, m4 — выдержал до лимита.
func _run_m3_test() -> void:
	var expect_way := "held" if test_script == "m4" else "turned"
	var ok := true
	var t0 := Time.get_ticks_msec()
	var scene: Node = get_tree().current_scene
	while not scene.finale_active and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	if not scene.finale_active:
		ok = false
		log_event("check_failed", {"what": "finale_not_started"})
	if ok:
		var player: Node3D = get_tree().get_first_node_in_group("player")
		if player == null:
			ok = false
			log_event("check_failed", {"what": "player_missing"})
		else:
			log_event("m3_finale_started", {"gallery": Phone.gallery.has("p13")})
			if not Phone.gallery.has("p13"):
				ok = false
				log_event("check_failed", {"what": "p13_not_pushed"})
			# ждём фазу «держись» (set_finale), затем имитируем исход
				t0 = Time.get_ticks_msec()
			while not player.finale_mode and Time.get_ticks_msec() - t0 < 20000:
				await get_tree().process_frame
			if not player.finale_mode:
				ok = false
				log_event("check_failed", {"what": "finale_mode_off"})
			else:
				if expect_way == "turned":
					player.rotation.y += 2.0
					player.yaw_dev = 2.0
				t0 = Time.get_ticks_msec()
				while scene.finale_done == "" and Time.get_ticks_msec() - t0 < 30000:
					await get_tree().process_frame
				log_event("m3_finale_done", {"way": scene.finale_done})
				if scene.finale_done != expect_way:
					ok = false
					log_event("check_failed", {"what": "wrong_outcome"})
	take_screenshot("m3")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

## M5: у друга — диалог, верит, сон, переход к своей квартире.
func _run_m5_test() -> void:
	var t0: int = 0
	var ok := true
	auto_choice = 0
	await get_tree().create_timer(1.0).timeout
	var scene: Node = get_tree().current_scene
	if scene == null or not scene.has_method("_talk"):
		ok = false
		log_event("check_failed", {"what": "scene_wrong"})
	if ok:
		await scene._talk()
		if not scene.get_node("Sofa").has_meta("can_sleep"):
			ok = false
			log_event("check_failed", {"what": "cannot_sleep"})
	if ok:
		await scene._sleep()
		t0 = Time.get_ticks_msec()
		var next_scene: Node = null
		while Time.get_ticks_msec() - t0 < 15000:
			next_scene = get_tree().current_scene
			if next_scene != null and next_scene.name == "L5Flat":
				break
			await get_tree().process_frame
		log_event("m5_next_scene", {"name": next_scene.name if next_scene else "none"})
		if next_scene == null or next_scene.name != "L5Flat":
			ok = false
			log_event("check_failed", {"what": "no_transition"})
	auto_choice = -1
	take_screenshot("m5")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

## M6: универ — разговор, вибрация, выход на улицу.
func _run_m6_test() -> void:
	var t0: int = 0
	var ok := true
	auto_choice = 0
	await get_tree().create_timer(1.0).timeout
	var scene: Node = get_tree().current_scene
	if scene == null or not scene.has_method("_talk"):
		ok = false
		log_event("check_failed", {"what": "scene_wrong"})
	if ok:
		await scene._talk()
		t0 = Time.get_ticks_msec()
		while not Phone.gallery.has("p03") and Time.get_ticks_msec() - t0 < 15000:
			await get_tree().process_frame
		if not Phone.gallery.has("p03"):
			ok = false
			log_event("check_failed", {"what": "p03_not_pushed"})
	if ok:
		scene._leave()
		t0 = Time.get_ticks_msec()
		var next_scene: Node = null
		while Time.get_ticks_msec() - t0 < 15000:
			next_scene = get_tree().current_scene
			if next_scene != null and next_scene.name == "M1Street":
				break
			await get_tree().process_frame
		log_event("m6_next_scene", {"name": next_scene.name if next_scene else "none"})
		if next_scene == null or next_scene.name != "M1Street":
			ok = false
			log_event("check_failed", {"what": "no_transition"})
	auto_choice = -1
	take_screenshot("m6")
	log_event("test_end", {"status": "ok" if ok else "fail"})
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

func _input(event: InputEvent) -> void:
	if OS.has_feature("release"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F12:
				take_screenshot("manual")
			KEY_F3:
				_overlay_visible = not _overlay_visible
				_overlay_layer.visible = _overlay_visible

func _make_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 100
	add_child(_overlay_layer)
	_overlay_label = Label.new()
	_overlay_label.position = Vector2(4, 2)
	_overlay_label.add_theme_font_size_override("font_size", 8)
	_overlay_layer.add_child(_overlay_label)

func _process(_delta: float) -> void:
	if not _overlay_visible or _overlay_label == null:
		return
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var pos := "n/a"
	if player:
		pos = "(%.1f, %.1f, %.1f)" % [player.position.x, player.position.y, player.position.z]
	_overlay_label.text = "FPS %d | tension %.0f | pos %s | test %s" % [Engine.get_frames_per_second(), Game.tension, pos, test_script]
